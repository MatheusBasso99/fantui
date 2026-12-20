module Fantui
  module SMC
    class Error < Exception; end

    class KeyNotFound < Error
      def initialize(key : String)
        super("SMC key not found: '#{key}'")
      end
    end

    class PermissionDenied < Error
      def initialize(key : String)
        super("permission denied writing '#{key}' (run fantui with sudo)")
      end
    end

    # Size and four-char data type (e.g. `"flt "`, `"ui8 "`) of an SMC key.
    record KeyInfo, size : Int32, type : String

    # Anything that can read and write SMC keys: the real `AppleSMC` driver
    # (`IOKitBackend`) or the simulated one used by `--demo` and the specs.
    abstract class Backend
      abstract def key_info(key : String) : KeyInfo
      abstract def read(key : String) : Bytes
      abstract def write(key : String, bytes : Bytes) : Nil
      # Keys whose name starts with `prefix` (e.g. 'T' for temperatures).
      abstract def keys(prefix : Char) : Array(String)
      abstract def close : Nil

      def key?(key : String) : Bool
        key_info(key)
        true
      rescue Error
        false
      end

      def read_value(key : String) : Float64
        Decoder.decode(key_info(key).type, read(key))
      end

      def write_value(key : String, value : Float64) : Nil
        write(key, Decoder.encode(key_info(key).type, value))
      end
    end
  end
end
