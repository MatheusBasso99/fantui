module Fangui
  # Applies the curve to the fans once per tick.
  #
  # Mirrors CurveFan's `CurveApplicator`: the temperature the curve sees and
  # the RPM written are both rate limited, and every path that stops the
  # curve hands the fans back to macOS.
  class Controller
    MAX_RPM_CHANGE_PER_SECOND         = 600.0
    MAX_TEMPERATURE_CHANGE_PER_SECOND =   3.0
    # Above this (°C) fangui always hands the fans back to macOS.
    THERMAL_GUARD = 105.0
    # Seconds the temperature must stay away from the current column before
    # the curve follows it: one delay for heating up, one for cooling down
    # (`/delay`). The curve always ends up on the temperature's own column —
    # this only keeps a short spike or dip from moving the fan.
    DEFAULT_DELAY_UP   =   0
    DEFAULT_DELAY_DOWN =   5
    MAX_DELAY          = 120

    enum State
      Monitor   # cannot write to the SMC (not root): only shows what it would do
      Auto      # the curve says Auto: macOS controls the fans
      Curve     # fangui drives the fans
      Guard     # thermal guard tripped: macOS controls the fans
      NoSensors # no temperature: macOS controls the fans
      NoFans    # fanless Mac (e.g. MacBook Air)
      Error     # SMC error: macOS controls the fans
      Stopped   # `fangui stop`: macOS controls the fans until `fangui start`
    end

    getter fans = [] of Fan
    getter temperatures = Temperatures.new(nil, nil, nil, nil)
    getter effective_temperature : Float64?
    getter active_column : Int32?
    # The column the temperature is in while a delay runs.
    getter pending_column : Int32?
    getter delay_up : Int32 = DEFAULT_DELAY_UP
    getter delay_down : Int32 = DEFAULT_DELAY_DOWN
    getter state = State::Monitor
    getter error : String?
    getter targets = {} of Int32 => Float64
    getter? can_write : Bool
    # False after `fangui stop`: the curve is kept but not applied.
    getter? active = true

    @controlled = Set(Int32).new
    @waited = 0.0
    @pending_rising = false
    @stopped = false
    @last_tick : Time::Instant?
    @wake = Channel(Nil).new(1)

    def initialize(@hardware : Hardware, @curve : Curve, @can_write : Bool)
    end

    # The level in effect for the active column (`nil` = Auto).
    def level : Int32?
      @active_column.try { |column| @curve[column] }
    end

    def controlling? : Bool
      @state.curve?
    end

    # Applies the curve again (`fangui start`, or when the editor opens).
    def activate : Nil
      @active = true
      poke
    end

    # Hands the fans back to macOS right away and keeps them there (`fangui stop`).
    def deactivate : Nil
      @active = false
      hand_back(State::Stopped)
      poke
    end

    def replace_curve(levels : Array(Int32?)) : Nil
      @curve.replace(levels)
      poke
    end

    def self.valid_delay?(seconds : Int32?) : Bool
      !seconds.nil? && 0 <= seconds <= MAX_DELAY
    end

    # Seconds to wait before following the temperature up / down.
    def set_delays(up : Int32, down : Int32) : Nil
      @delay_up = up.clamp(0, MAX_DELAY)
      @delay_down = down.clamp(0, MAX_DELAY)
      poke
    end

    def status : Status
      Status.new.tap do |status|
        status.active = active?
        status.state = @state
        status.fans = @fans
        status.temperatures = @temperatures
        status.effective_temperature = @effective_temperature
        status.active_column = @active_column
        status.level = level
        status.pending_column = @pending_column
        status.pending_in = pending_in
        status.delay_up = @delay_up
        status.delay_down = @delay_down
        status.targets = @targets.dup
        status.curve = @curve.levels.dup
        status.error = @error
        status.can_write = can_write?
      end
    end

    # Runs `tick` every second (or sooner after `poke`) until `shutdown`.
    def run(&on_tick : ->) : Nil
      until @stopped
        tick
        on_tick.call
        select
        when @wake.receive
        when timeout(1.second)
        end
      end
    end

    # Asks the loop in `run` to apply the curve now (e.g. after an edit).
    def poke : Nil
      select
      when @wake.send(nil)
      else
      end
    end

    # One control step; `interval` is the time since the last one, in seconds.
    def tick(interval : Float64 = elapsed) : Nil
      return if @stopped
      @fans = @hardware.fans
      @temperatures = @hardware.temperatures
      @error = nil

      unless raw = @temperatures.control
        @effective_temperature = @active_column = @pending_column = nil
        return hand_back(State::NoSensors)
      end

      effective = Controller.rate_limited(@effective_temperature || raw, raw,
        MAX_TEMPERATURE_CHANGE_PER_SECOND * interval)
      @effective_temperature = effective
      @active_column = column = follow(effective, interval)

      if @fans.empty?
        hand_back(State::NoFans)
      elsif !active?
        hand_back(State::Stopped)
      elsif !can_write?
        @state = State::Monitor
      elsif raw >= THERMAL_GUARD
        hand_back(State::Guard)
      elsif level = @curve[column]
        drive(level, interval)
        @state = State::Curve if running?
        @fans = @hardware.fans # show the mode/target just written
      else
        hand_back(State::Auto)
      end
    rescue ex : SMC::PermissionDenied
      @can_write = false
      @error = ex.message
      @state = State::Monitor
    rescue ex : SMC::Error
      @error = ex.message
      hand_back(State::Error)
    end

    # Stops the loop and gives every fan fangui touched back to macOS.
    # Safe to call more than once.
    def shutdown : Nil
      @stopped = true
      release_all
      poke
    end

    # Seconds left before the curve moves to `pending_column`.
    def pending_in : Float64?
      return unless @pending_column
      delay = (@pending_rising ? @delay_up : @delay_down).to_f
      (delay - @waited).clamp(0.0, delay)
    end

    def self.rate_limited(current : Float64, target : Float64, max_change : Float64) : Float64
      delta = target - current
      return target if delta.abs <= max_change
      current + (delta > 0 ? max_change : -max_change)
    end

    # The column the curve uses: the temperature's own column, except that
    # another one takes over only once the temperature has been away from
    # the current column, on the same side, for that side's delay. The wait
    # does not restart when the temperature crosses further columns, so a
    # steady climb is followed after one delay, not one per column.
    private def follow(temperature : Float64, interval : Float64) : Int32
      target = Curve.column_of(temperature)
      current = @active_column
      return settle(target) if current.nil? || target == current

      rising = target > current
      @waited = @pending_column && @pending_rising == rising ? @waited + interval : 0.0
      @pending_column = target
      @pending_rising = rising
      return current if @waited < (rising ? @delay_up : @delay_down)
      settle(target)
    end

    private def settle(column : Int32) : Int32
      @pending_column = nil
      @waited = 0.0
      column
    end

    private def drive(level : Int32, interval : Float64) : Nil
      @fans.each do |fan|
        return unless running?
        # Also re-takes the fan after sleep, when the SMC resets it to auto.
        unless fan.mode.manual? && @controlled.includes?(fan.index)
          @controlled << fan.index
          @hardware.unlock(fan.index)
        end
        # unlock may have waited for the SMC, and `stop` may have come meanwhile
        return release_all unless running?

        goal = Curve.rpm_for(level, fan.min, fan.max)
        current = @targets[fan.index]? || fan.actual.clamp(fan.min, fan.max)
        step = Controller.rate_limited(current, goal, MAX_RPM_CHANGE_PER_SECOND * interval)
        @targets[fan.index] = @hardware.set_target(fan.index, step)
      end
    end

    private def running? : Bool
      !@stopped && active?
    end

    private def hand_back(state : State) : Nil
      release_all
      @state = state
    end

    private def release_all : Nil
      @controlled.each do |index|
        @hardware.restore(index)
      rescue ex : SMC::Error
        @error = "could not restore fan #{index}: #{ex.message}"
      end
      @controlled.clear
      @targets.clear
    end

    private def elapsed : Float64
      now = Time.instant
      seconds = @last_tick.try { |last| (now - last).total_seconds } || 1.0
      @last_tick = now
      seconds.clamp(0.1, 2.0)
    end
  end

  # A snapshot of what the controller is doing: what the editor draws and
  # what the daemon sends to `fangui` and `fangui status`.
  class Status
    include JSON::Serializable

    property version : String = VERSION
    property? active : Bool = true
    property state : Controller::State = Controller::State::Monitor
    property fans : Array(Fan) = [] of Fan
    property temperatures : Temperatures = Temperatures.new(nil, nil, nil, nil)
    property effective_temperature : Float64?
    property active_column : Int32?
    property pending_column : Int32?
    property pending_in : Float64?
    property delay_up : Int32 = Controller::DEFAULT_DELAY_UP
    property delay_down : Int32 = Controller::DEFAULT_DELAY_DOWN
    property level : Int32?
    property targets : Hash(Int32, Float64) = {} of Int32 => Float64
    property curve : Array(Int32?) = Curve::DEFAULT.dup
    property error : String?
    property? can_write : Bool = false

    def initialize
    end
  end
end
