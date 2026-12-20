require "json"

module Fangui
  module Daemon
    # What the daemon keeps across restarts and reboots: whether the curve
    # is on (`fangui stop` turns it off), the curve itself and its delays.
    # Lives in a root-owned folder, so no user can tamper with it.
    class StateStore
      DEFAULT_PATH = Path.new("/Library/Application Support/fangui/state.json")

      struct State
        include JSON::Serializable

        property? active : Bool = true
        property curve : Array(Int32?) = Curve::DEFAULT.dup
        property delay_up : Int32 = Controller::DEFAULT_DELAY_UP
        property delay_down : Int32 = Controller::DEFAULT_DELAY_DOWN

        def initialize(@active = true, @curve = Curve::DEFAULT.dup,
                       @delay_up = Controller::DEFAULT_DELAY_UP, @delay_down = Controller::DEFAULT_DELAY_DOWN)
        end
      end

      getter path : Path

      def initialize(@path : Path = DEFAULT_PATH)
      end

      def load : State
        return State.new unless File.exists?(@path)
        state = State.from_json(File.read(@path))
        state.curve = Curve::DEFAULT.dup unless Curve.valid?(state.curve)
        state.delay_up = Controller::DEFAULT_DELAY_UP unless Controller.valid_delay?(state.delay_up)
        state.delay_down = Controller::DEFAULT_DELAY_DOWN unless Controller.valid_delay?(state.delay_down)
        state
      rescue JSON::ParseException | JSON::SerializableError | File::Error
        State.new
      end

      def save(state : State) : Nil
        Dir.mkdir_p(@path.parent, 0o755)
        temp = Path.new("#{@path}.tmp")
        File.write(temp, state.to_pretty_json + "\n", perm: 0o644)
        File.rename(temp, @path)
      end
    end
  end
end
