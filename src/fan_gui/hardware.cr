module FanGui
  lib LibSysctl
    fun sysctlbyname(name : LibC::Char*, oldp : Void*, oldlenp : LibC::SizeT*,
                     newp : Void*, newlen : LibC::SizeT) : LibC::Int
  end

  # Fan modes as stored in `F<n>Md` / `F<n>md` (CurveFan's `FanMode`).
  enum FanMode
    Auto   = 0
    Manual = 1
    System = 3
  end

  record Fan, index : Int32, actual : Float64, min : Float64, max : Float64,
    target : Float64, mode : FanMode do
    # Where the current speed sits inside the fan's range, 0.0..1.0.
    def ratio : Float64
      return 0.0 if max <= min
      ((actual - min) / (max - min)).clamp(0.0, 1.0)
    end
  end

  record Temperatures, cpu : Float64?, cpu_max : Float64?, gpu : Float64?, memory : Float64? do
    # The temperature the fan curve follows: the hotter of the CPU and GPU averages.
    def control : Float64?
      [cpu, gpu].compact.max?
    end
  end

  # Apple Silicon fans and temperature sensors on top of an SMC backend.
  #
  # Fan unlock/restore follows CurveFan's helper (`CommandHandler.swift`),
  # but probes the keys instead of trusting the chip generation: some
  # M-series machines (e.g. M4 on macOS 27) have no `Ftst` key at all.
  class Hardware
    SENSOR_RANGE = 5.0..130.0

    getter chip : String
    getter smc : SMC::Backend
    getter cpu_keys = [] of String
    getter gpu_keys = [] of String
    getter memory_keys = [] of String

    @mode_keys = {} of Int32 => String
    @ftst : Bool?

    def self.chip_name : String
      size = LibC::SizeT.new(0)
      return "Unknown" unless LibSysctl.sysctlbyname("machdep.cpu.brand_string", nil, pointerof(size), nil, 0) == 0
      buffer = Bytes.new(size)
      return "Unknown" unless LibSysctl.sysctlbyname("machdep.cpu.brand_string", buffer, pointerof(size), nil, 0) == 0
      String.new(buffer[0, Math.max(size.to_i - 1, 0)]).strip
    end

    def self.apple_silicon?(chip : String) : Bool
      chip.starts_with?("Apple M")
    end

    def initialize(@smc : SMC::Backend, @chip : String = Hardware.chip_name)
      discover_sensors
    end

    def fan_count : Int32
      @smc.read_value("FNum").to_i
    rescue SMC::Error
      0
    end

    def fans : Array(Fan)
      Array(Fan).new(fan_count) { |index| fan(index) }
    end

    def fan(index : Int32) : Fan
      Fan.new(
        index: index,
        actual: @smc.read_value("F#{index}Ac"),
        min: @smc.read_value("F#{index}Mn"),
        max: @smc.read_value("F#{index}Mx"),
        target: @smc.read_value("F#{index}Tg"),
        mode: FanMode.from_value?(@smc.read_value(mode_key(index)).to_i) || FanMode::Auto,
      )
    end

    def temperatures : Temperatures
      cpu = readings(@cpu_keys)
      Temperatures.new(
        cpu: average(cpu),
        cpu_max: cpu.max?,
        gpu: average(readings(@gpu_keys)),
        memory: average(readings(@memory_keys)),
      )
    end

    # Takes the fan away from macOS so `set_target` sticks.
    def unlock(index : Int32) : Nil
      if ftst?
        @smc.write_value("Ftst", 1.0)
        100.times do
          break unless @smc.read_value(mode_key(index)).to_i == FanMode::System.value
          sleep 100.milliseconds
        end
      end
      @smc.write_value(mode_key(index), FanMode::Manual.value.to_f64)
    end

    # Hands the fan back to macOS automatic control.
    def restore(index : Int32) : Nil
      @smc.write_value(mode_key(index), FanMode::Auto.value.to_f64)
      @smc.write_value("Ftst", 0.0) if ftst?
    end

    # Writes a target RPM, clamped to the fan's own range.
    def set_target(index : Int32, rpm : Float64) : Float64
      min = @smc.read_value("F#{index}Mn")
      max = @smc.read_value("F#{index}Mx")
      clamped = rpm.clamp(min, max)
      @smc.write_value("F#{index}Tg", clamped)
      clamped
    end

    def mode_key(index : Int32) : String
      @mode_keys[index] ||= begin
        candidates = ["F#{index}Md", "F#{index}md"]
        candidates.reverse! if @chip.includes?("M5")
        candidates.find { |key| @smc.key?(key) } || raise SMC::KeyNotFound.new("fan #{index} mode key")
      end
    end

    private def ftst? : Bool
      @ftst = @smc.key?("Ftst") if @ftst.nil?
      @ftst == true
    end

    # Finds every readable temperature key instead of relying on a per-chip
    # table: the key names move around between M1, M2, M3, M4 and M5.
    private def discover_sensors : Nil
      @smc.keys.each do |key|
        list = case key[0, 2]?
               when "Tp", "Te" then @cpu_keys
               when "Tg"       then @gpu_keys
               when "Tm"       then @memory_keys
               end
        next unless list
        next unless (value = read_sensor(key)) && SENSOR_RANGE.includes?(value)
        list << key
      end
    rescue SMC::Error
      # No key enumeration: temperatures stay empty and the curve stays on Auto.
    end

    private def readings(keys : Array(String)) : Array(Float64)
      keys.compact_map { |key| read_sensor(key) }.select { |value| SENSOR_RANGE.includes?(value) }
    end

    private def read_sensor(key : String) : Float64?
      info = @smc.key_info(key)
      return unless info.type.in?("flt ", "sp78", "fpe2")
      @smc.read_value(key)
    rescue SMC::Error
      nil
    end

    private def average(values : Array(Float64)) : Float64?
      values.sum / values.size unless values.empty?
    end
  end
end
