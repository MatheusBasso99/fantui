require "./lib_iokit"

module Fantui
  module SMC
    # Direct connection to the `AppleSMC` IOKit service.
    # Reading works as a normal user; writing (fan control) needs root.
    # Ported from CurveFan's `SMCService`.
    class IOKitBackend < Backend
      @conn : UInt32 = 0_u32
      @info_cache = {} of String => KeyInfo

      def initialize
        {% unless flag?(:darwin) && flag?(:aarch64) %}
          raise Error.new("fantui only supports Apple Silicon Macs")
        {% end %}
        raise Error.new("SMCParam must be 80 bytes") unless sizeof(LibIOKit::SMCParam) == 80

        service = LibIOKit.IOServiceGetMatchingService(0_u32, LibIOKit.IOServiceMatching("AppleSMC"))
        raise Error.new("AppleSMC service not available") if service == 0

        conn = 0_u32
        result = LibIOKit.IOServiceOpen(service, LibIOKit.mach_task_self_, 0_u32, pointerof(conn))
        LibIOKit.IOObjectRelease(service)
        raise Error.new("SMC connect failed: 0x#{result.to_u32!.to_s(16)}") unless result == LibIOKit::KERN_SUCCESS
        @conn = conn
      end

      def key_info(key : String) : KeyInfo
        @info_cache[key] ||= begin
          input = LibIOKit::SMCParam.new
          input.key = Decoder.fourcc(key)
          input.data8 = LibIOKit::SMC_CMD_READ_KEYINFO
          info = call(input, key).key_info
          KeyInfo.new(info.data_size.to_i32, Decoder.from_fourcc(info.data_type))
        end
      end

      def read(key : String) : Bytes
        read_raw(key) { |bytes, _| bytes.dup }
      end

      # Decodes straight from the driver's reply, without copying the bytes:
      # this runs ~80 times a second in the daemon.
      def read_value(key : String) : Float64
        read_raw(key) { |bytes, type| Decoder.decode(type, bytes) }
      end

      def write(key : String, bytes : Bytes) : Nil
        info = key_info(key)
        unless bytes.size == info.size
          raise Error.new("size mismatch for '#{key}': expected #{info.size}, got #{bytes.size}")
        end

        input = LibIOKit::SMCParam.new
        input.key = Decoder.fourcc(key)
        input.key_info.data_size = info.size.to_u32
        input.data8 = LibIOKit::SMC_CMD_WRITE_BYTES
        bytes.each_with_index { |byte, i| input.bytes[i] = byte }
        call(input, key, writing: true)
      end

      # The SMC has 1-2k keys; only names starting with `prefix` become
      # Strings, the rest is skipped by comparing the four-char code.
      def keys(prefix : Char) : Array(String)
        count = read_value("#KEY").to_i
        list = [] of String
        count.times do |index|
          input = LibIOKit::SMCParam.new
          input.data8 = LibIOKit::SMC_CMD_READ_INDEX
          input.data32 = index.to_u32
          code = call(input, nil).key
          list << Decoder.from_fourcc(code) if (code >> 24) == prefix.ord
        rescue Error
          next
        end
        list
      end

      def close : Nil
        return if @conn == 0
        LibIOKit.IOServiceClose(@conn)
        @conn = 0_u32
      end

      private def read_raw(key : String, &)
        info = key_info(key)
        raise Error.new("SMC key '#{key}' is larger than 32 bytes") if info.size > 32

        input = LibIOKit::SMCParam.new
        input.key = Decoder.fourcc(key)
        input.key_info.data_size = info.size.to_u32
        input.data8 = LibIOKit::SMC_CMD_READ_BYTES
        output = call(input, key)
        bytes = output.bytes
        yield bytes.to_slice[0, info.size], info.type
      end

      # `key` only names the key in error messages (nil while enumerating).
      private def call(input : LibIOKit::SMCParam, key : String?, writing = false) : LibIOKit::SMCParam
        raise Error.new("SMC connection is closed") if @conn == 0

        output = LibIOKit::SMCParam.new
        output_size = LibC::SizeT.new(sizeof(LibIOKit::SMCParam))
        result = LibIOKit.IOConnectCallStructMethod(
          @conn, LibIOKit::KERNEL_INDEX_SMC,
          pointerof(input).as(Void*), LibC::SizeT.new(sizeof(LibIOKit::SMCParam)),
          pointerof(output).as(Void*), pointerof(output_size))

        case result
        when LibIOKit::KERN_SUCCESS
          # fall through to the SMC result code
        when LibIOKit::IO_RETURN_NOT_PRIVILEGED, LibIOKit::IO_RETURN_NOT_PERMITTED
          raise PermissionDenied.new(key || "?")
        else
          raise Error.new("IOConnectCall failed for '#{key}': 0x#{result.to_u32!.to_s(16)}")
        end

        case output.result
        when 0                                      then output
        when LibIOKit::SMC_RESULT_KEY_NOT_FOUND     then raise KeyNotFound.new(key || "?")
        when LibIOKit::SMC_RESULT_PERMISSION_DENIED then raise PermissionDenied.new(key || "?")
        else
          raise Error.new("SMC returned code #{output.result} for '#{key}'#{" (write)" if writing}")
        end
      end
    end
  end
end
