require "socket"

lib LibGC
  fun set_free_space_divisor = GC_set_free_space_divisor(value : LibC::ULong)
end

module Fangui
  module Daemon
    # `fangui daemon`: run by launchd as root. Applies the curve every second,
    # answers the editor and `fangui start|stop|status` on a Unix socket, and
    # hands the fans back to macOS when it is stopped or killed.
    class Server
      # Boehm GC collects once N/divisor bytes were allocated (N ≈ live heap
      # x2); the default 3 lets the heap creep up for minutes, 30 holds the
      # daemon at ~3.2 MB with the editor polling it. See bench/README.md.
      GC_FREE_SPACE_DIVISOR = 30

      getter controller : Controller
      getter socket_path : String

      @server : UNIXServer?
      @shut_down = false
      @last_report : {Controller::State, Int32?, String?}?

      def initialize(@hardware : Hardware, @store : StateStore = StateStore.new,
                     @socket_path : String = SOCKET_PATH, @log : IO = STDERR, can_write : Bool = true)
        saved = @store.load
        @curve = Curve.new(saved.curve)
        @controller = Controller.new(@hardware, @curve, can_write)
        @controller.set_delays(saved.delay_up, saved.delay_down)
        @controller.deactivate unless saved.active?
        @own_uid = LibUser.geteuid
      end

      # Only root, the daemon's own user and whoever is logged in at the
      # Mac's screen may talk to it (CurveFan's `isAuthorizedPeer`).
      def self.authorized?(peer : UInt32?, own : UInt32, console : UInt32?) : Bool
        return false unless peer
        peer == 0 || peer == own || peer == console
      end

      def run : Nil
        tune_gc
        server = listen
        trap_signals
        log("started, curve #{@controller.active? ? "on" : "stopped"}")
        spawn(name: "fangui-curve") { drive }
        while socket = server.accept?
          spawn(name: "fangui-client") { serve(socket) }
        end
      ensure
        shutdown
      end

      # GC_FREE_SPACE_DIVISOR in the environment still wins (benchmarks).
      private def tune_gc : Nil
        return if ENV.has_key?("GC_FREE_SPACE_DIVISOR")
        LibGC.set_free_space_divisor(GC_FREE_SPACE_DIVISOR)
      end

      def listen : UNIXServer
        File.delete?(@socket_path)
        server = UNIXServer.new(@socket_path)
        # Anyone may connect; every connection is checked in `serve`.
        File.chmod(@socket_path, 0o666)
        @server = server
      end

      # Fans back to macOS, socket removed. The saved state is untouched, so
      # after a reboot the curve comes back unless `fangui stop` was used.
      def shutdown : Nil
        return if @shut_down
        @shut_down = true
        @controller.shutdown
        File.delete?(@socket_path)
        log("exiting, fans handed back to macOS")
        # Last: closing wakes the accept loop, which then lets the process end.
        @server.try(&.close)
      end

      def handle(request : Request) : Response
        case request.command
        when "status"
          # nothing to change
        when "start"
          log("curve on") unless @controller.active?
          @controller.activate
          persist
        when "stop"
          log("stopped by fangui stop, fans handed back to macOS") if @controller.active?
          @controller.deactivate
          persist
        when "set_curve"
          levels = request.curve
          return Response.new(false, "invalid curve") unless levels && Curve.valid?(levels)
          @controller.replace_curve(levels)
          persist
        when "set_delay"
          return Response.new(false, "invalid delay (0–#{Controller::MAX_DELAY} seconds)") unless delays(request)
          persist
        else
          return Response.new(false, "unknown command '#{request.command}'")
        end
        Response.new(true, status: @controller.status)
      end

      # Applies the delays of a `set_delay` request; false if they are not valid.
      private def delays(request : Request) : Bool
        up, down = request.delay_up, request.delay_down
        return false unless up && down && Controller.valid_delay?(up) && Controller.valid_delay?(down)
        @controller.set_delays(up, down)
        true
      end

      def handle_line(line : String?) : Response
        return Response.new(false, "empty request") unless line
        handle(Request.from_json(line))
      rescue ex : JSON::ParseException | JSON::SerializableError
        Response.new(false, "bad request: #{ex.message}")
      end

      private def serve(socket : UNIXSocket) : Nil
        socket.buffer_size = 512 # requests are ~40 bytes; the default is 8 KiB each way
        socket.read_timeout = 5.seconds
        socket.write_timeout = 5.seconds
        allowed = Server.authorized?(Privileges.peer_uid(socket), @own_uid, Privileges.console_uid)
        response = if allowed
                     handle_line(socket.gets(limit: MAX_LINE))
                   else
                     Response.new(false, "not allowed: only root and the user logged in at this Mac")
                   end
        response.to_json(socket) # straight into the socket, no intermediate String
        socket << '\n'
        socket.flush
      rescue IO::Error | Socket::Error
        # the client went away
      ensure
        socket.close
      end

      private def drive : Nil
        @controller.run { report }
      rescue ex
        log("fan control crashed: #{ex.message}")
        shutdown
        exit 1 # launchd starts a fresh daemon
      end

      private def persist : Nil
        @store.save(StateStore::State.new(@controller.active?, @curve.levels.dup,
          @controller.delay_up, @controller.delay_down))
      rescue ex : File::Error
        log("could not save #{@store.path}: #{ex.message}")
      end

      # Logs state changes and errors, not every tick.
      private def report : Nil
        current = {@controller.state, @controller.level, @controller.error}
        return if current == @last_report
        @last_report = current
        state, level, error = current
        log("#{state.to_s.downcase}#{" #{Curve.level_label(level)}" if state.curve?}#{" — #{error}" if error}")
      end

      private def log(message : String) : Nil
        @log.puts("#{Time.local.to_s("%F %T")} fangui: #{message}")
        @log.flush
      rescue IO::Error
      end

      private def trap_signals : Nil
        {Signal::TERM, Signal::INT, Signal::HUP}.each do |signal|
          signal.trap do
            shutdown
            exit 0
          end
        end
      end
    end
  end
end
