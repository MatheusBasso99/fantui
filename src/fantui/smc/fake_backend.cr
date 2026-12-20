module Fantui
  module SMC
    # A simulated SMC, in the spirit of CurveFan's `FakeSMC`.
    # Used by `fantui --demo` (no hardware access at all) and by the specs.
    class FakeBackend < Backend
      # Every write that reached the "hardware", in order.
      getter writes = [] of {String, Float64}
      property? allow_writes : Bool
      # When set, every temperature sensor reports this value.
      property temperature : Float64?

      @values = {} of String => Float64
      @types = {} of String => String
      @started_at : Time::Instant

      def initialize(fans : Int32 = 1, @allow_writes = true, @ftst = false,
                     @min_rpm = 1000.0, @max_rpm = 4900.0, @temperature = nil)
        @started_at = Time.instant
        define("FNum", "ui8 ", fans.to_f64)
        define("Ftst", "ui8 ", 0.0) if @ftst
        fans.times do |fan|
          define("F#{fan}Ac", "flt ", @min_rpm)
          define("F#{fan}Mn", "flt ", @min_rpm)
          define("F#{fan}Mx", "flt ", @max_rpm)
          define("F#{fan}Tg", "flt ", @min_rpm)
          define("F#{fan}Md", "ui8 ", 0.0)
        end
        %w[Tp01 Tp05 Tp09 Tp0D Te05 Te09].each { |key| define(key, "flt ", 0.0) }
        %w[Tg0D Tg0L].each { |key| define(key, "flt ", 0.0) }
        define("Tm0p", "flt ", 0.0)
      end

      def key_info(key : String) : KeyInfo
        type = @types[key]? || raise KeyNotFound.new(key)
        KeyInfo.new(type == "flt " || type == "ui32" ? 4 : (type == "ui16" ? 2 : 1), type)
      end

      def read(key : String) : Bytes
        info = key_info(key)
        simulate(key)
        Decoder.encode(info.type, @values[key])
      end

      def write(key : String, bytes : Bytes) : Nil
        info = key_info(key)
        raise PermissionDenied.new(key) unless allow_writes?
        value = Decoder.decode(info.type, bytes)
        @writes << {key, value}
        @values[key] = value
      end

      def keys(prefix : Char) : Array(String)
        @types.keys.select(&.starts_with?(prefix))
      end

      def close : Nil
      end

      # Direct access for specs.
      def value(key : String) : Float64
        @values[key]
      end

      def set(key : String, value : Float64) : Nil
        @values[key] = value
      end

      private def define(key : String, type : String, value : Float64) : Nil
        @types[key] = type
        @values[key] = value
      end

      private def simulate(key : String) : Nil
        if key.starts_with?("T") && key != "Ftst"
          @values[key] = sensor_temperature(key)
        elsif key.starts_with?('F') && key.ends_with?("Ac")
          fan = key[1]
          manual = @values["F#{fan}Md"] == 1.0
          goal = manual ? @values["F#{fan}Tg"] : auto_rpm
          current = @values[key]
          @values[key] = current + (goal - current) * 0.35
        end
      end

      private def base_temperature : Float64
        @temperature || begin
          seconds = (Time.instant - @started_at).total_seconds
          65.0 + 32.0 * Math.sin(seconds * 2 * Math::PI / 90.0)
        end
      end

      private def sensor_temperature(key : String) : Float64
        offset = case key[1]?
                 when 'g' then -6.0
                 when 'm' then -12.0
                 else          (key.bytes.sum(0) % 5) - 2.0
                 end
        base_temperature + offset
      end

      # What "macOS" would do on its own in auto mode.
      private def auto_rpm : Float64
        ratio = ((base_temperature - 55.0) / 40.0).clamp(0.0, 1.0)
        @min_rpm + (@max_rpm - @min_rpm) * ratio
      end
    end
  end
end
