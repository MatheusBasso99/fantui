module Fangui
  module SMC
    # Pure byte <-> Float64 conversion for SMC data types.
    # Ported from CurveFan's `SMCDecoder`.
    module Decoder
      extend self

      def decode(type : String, bytes : Bytes) : Float64
        case type
        when "flt " then need(bytes, 4, type) { IO::ByteFormat::LittleEndian.decode(Float32, bytes).to_f64 }
        when "sp78" then need(bytes, 2, type) { IO::ByteFormat::BigEndian.decode(Int16, bytes) / 256.0 }
        when "fpe2" then need(bytes, 2, type) { IO::ByteFormat::BigEndian.decode(UInt16, bytes) / 4.0 }
        when "ui8 " then need(bytes, 1, type) { bytes[0].to_f64 }
        when "si8 " then need(bytes, 1, type) { bytes[0].to_i8!.to_f64 }
        when "ui16" then need(bytes, 2, type) { IO::ByteFormat::BigEndian.decode(UInt16, bytes).to_f64 }
        when "ui32" then need(bytes, 4, type) { IO::ByteFormat::BigEndian.decode(UInt32, bytes).to_f64 }
        else
          raise Error.new("unsupported SMC data type '#{type}'")
        end
      end

      def encode(type : String, value : Float64) : Bytes
        io = IO::Memory.new
        case type
        when "flt " then io.write_bytes(value.to_f32, IO::ByteFormat::LittleEndian)
        when "ui8 " then io.write_bytes(clamp_int(value, UInt8), IO::ByteFormat::BigEndian)
        when "ui16" then io.write_bytes(clamp_int(value, UInt16), IO::ByteFormat::BigEndian)
        when "ui32" then io.write_bytes(clamp_int(value, UInt32), IO::ByteFormat::BigEndian)
        else
          raise Error.new("cannot encode SMC data type '#{type}'")
        end
        io.to_slice
      end

      # Packs a key name into the big-endian four-char code the driver expects.
      def fourcc(key : String) : UInt32
        key.ljust(4).to_slice[0, 4].reduce(0_u32) { |acc, byte| (acc << 8) | byte }
      end

      def from_fourcc(code : UInt32) : String
        String.new(Bytes[(code >> 24).to_u8!, (code >> 16).to_u8!, (code >> 8).to_u8!, code.to_u8!])
      end

      private def need(bytes : Bytes, size : Int32, type : String, &)
        raise Error.new("'#{type}' needs #{size} bytes, got #{bytes.size}") if bytes.size < size
        yield
      end

      private def clamp_int(value : Float64, type : T.class) : T forall T
        type.new(value.round.clamp(T::MIN.to_f64, T::MAX.to_f64))
      end
    end
  end
end
