require "json"
require "socket"

module Fangui
  # The background service: a root LaunchDaemon that owns the SMC and keeps
  # the curve running after the editor closes, until `fangui stop`.
  #
  # Same split as CurveFan (unprivileged UI, privileged helper on a Unix
  # socket), with one JSON object per line instead of length-prefixed frames.
  module Daemon
    SOCKET_PATH = "/var/run/fangui.sock"
    MAX_LINE    = 8192

    class Error < Exception; end

    # Not installed, not running, or not answering.
    class Unreachable < Error; end

    struct Request
      include JSON::Serializable

      COMMANDS = %w[status start stop set_curve set_delay]

      getter command : String
      getter curve : Array(Int32?)?
      getter delay_up : Int32?
      getter delay_down : Int32?

      def initialize(@command : String, @curve : Array(Int32?)? = nil,
                     @delay_up : Int32? = nil, @delay_down : Int32? = nil)
      end
    end

    struct Response
      include JSON::Serializable

      getter? ok : Bool
      getter error : String?
      getter status : Status?

      def initialize(@ok : Bool, @error : String? = nil, @status : Status? = nil)
      end
    end

    # Talks to the daemon. `FANGUI_SOCKET` overrides the socket (development).
    class Client
      getter path : String

      def self.default_path : String
        ENV["FANGUI_SOCKET"]?.presence || SOCKET_PATH
      end

      def initialize(@path : String = Client.default_path, @timeout : Time::Span = 3.seconds)
      end

      def status : Status
        call(Request.new("status"))
      end

      def start : Status
        call(Request.new("start"))
      end

      def stop : Status
        call(Request.new("stop"))
      end

      def apply_curve(levels : Array(Int32?)) : Status
        call(Request.new("set_curve", levels))
      end

      def apply_delay(up : Int32, down : Int32) : Status
        call(Request.new("set_delay", delay_up: up, delay_down: down))
      rescue ex : Error
        raise ex unless ex.message.to_s.includes?("unknown command")
        raise Error.new("this daemon is too old for /delay: update it with sudo fangui install")
      end

      def reachable? : Bool
        status
        true
      rescue Error
        false
      end

      private def call(request : Request) : Status
        response = exchange(request)
        raise Error.new(response.error || "daemon refused '#{request.command}'") unless response.ok?
        response.status || raise Error.new("daemon sent no status")
      end

      private def exchange(request : Request) : Response
        UNIXSocket.open(@path) do |socket|
          socket.read_timeout = @timeout
          socket.write_timeout = @timeout
          socket.puts(request.to_json)
          line = socket.gets(limit: 1_000_000) || raise Unreachable.new("daemon closed the connection")
          Response.from_json(line)
        end
      rescue ex : Socket::Error | IO::Error | File::Error
        raise Unreachable.new("daemon not reachable at #{@path} (#{ex.message})")
      rescue ex : JSON::ParseException | JSON::SerializableError
        raise Error.new("unexpected answer from the daemon: #{ex.message}")
      end
    end
  end
end
