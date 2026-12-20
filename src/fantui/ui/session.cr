module Fantui
  module UI
    # Where the editor gets its numbers from and sends curve edits to:
    # the background daemon, or (without one) a controller of its own.
    abstract class Session
      # Shown once when the editor opens.
      getter notice : String?
      # Printed after the editor closes.
      getter farewell : String?

      abstract def status : Status
      abstract def daemon? : Bool
      # Background loop: calls the block whenever there is something new to draw.
      abstract def run(&on_update : ->) : Nil
      # Sends the edited curve; returns an error message if that failed.
      abstract def curve_changed(levels : Array(Int32?)) : String?
      # Sends the delays (seconds); returns an error message if that failed.
      abstract def delay_changed(up : Int32, down : Int32) : String?
      # Called once when the editor closes.
      abstract def finish : Nil
    end

    # The daemon drives the fans; the editor only shows and edits.
    # Closing the editor leaves the curve running.
    class RemoteSession < Session
      REFRESH = 1.second

      getter status : Status

      @finished = false
      @wake = Channel(Nil).new(1)

      def initialize(@client : Daemon::Client, @status : Status)
        if @status.version != VERSION
          @notice = "the daemon is fantui #{@status.version}, this is #{VERSION}: update it with sudo fantui install"
        end
        @farewell = "fantui: the curve keeps running in the background — `fantui stop` hands the fans back to macOS"
      end

      def daemon? : Bool
        true
      end

      def run(&on_update : ->) : Nil
        until @finished
          refresh
          on_update.call
          select
          when @wake.receive
          when timeout(REFRESH)
          end
        end
      end

      def curve_changed(levels : Array(Int32?)) : String?
        @status = @client.apply_curve(levels)
        nil
      rescue ex : Daemon::Error
        ex.message
      end

      def delay_changed(up : Int32, down : Int32) : String?
        @status = @client.apply_delay(up, down)
        nil
      rescue ex : Daemon::Error
        ex.message
      end

      def finish : Nil
        @finished = true
        @client.start
      rescue ex : Daemon::Error
        @farewell = "fantui: could not reach the daemon (#{ex.message})"
      end

      private def refresh : Nil
        @status = @client.status
      rescue ex : Daemon::Error
        @status.error = ex.message # keep the last numbers on screen
      end
    end

    # No daemon (or `--demo`): the editor drives the fans itself, as root,
    # and hands them back to macOS when it closes.
    class LocalSession < Session
      def initialize(@controller : Controller, @hardware : Hardware, @notice : String? = nil)
      end

      def status : Status
        @controller.status
      end

      def daemon? : Bool
        false
      end

      def run(&on_update : ->) : Nil
        @controller.run { on_update.call }
      end

      # The controller keeps its own Curve: hand it the edited levels.
      def curve_changed(levels : Array(Int32?)) : String?
        @controller.replace_curve(levels)
        nil
      end

      def delay_changed(up : Int32, down : Int32) : String?
        @controller.set_delays(up, down)
        nil
      end

      def finish : Nil
        @controller.shutdown
        @hardware.smc.close
      end
    end
  end
end
