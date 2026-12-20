module Fantui
  module UI
    # The interactive loop: terminal in, frames out, session in the background.
    class Runner
      include TUI

      enum Event
        Tick
        Resize
        Quit
      end

      @events = Channel(Key | Event).new(256)
      @finished = false
      @fatal : String?

      def initialize(@app : App, @session : Session, @terminal : Terminal = Terminal.new)
        @truecolor = Theme.truecolor?
      end

      def run : Nil
        at_exit { finish }
        trap_signals
        @terminal.enter
        spawn(name: "fantui-input") { read_input }
        spawn(name: "fantui-session") { follow_session }

        until @app.quit?
          render
          select
          when event = @events.receive
            handle(event)
          when timeout(500.milliseconds)
          end
          @app.expire_notice
        end
      ensure
        finish
      end

      # Fans first (safety), then the terminal. Runs once.
      def finish : Nil
        return if @finished
        @finished = true
        @session.finish
        @terminal.leave
        (@fatal || @session.farewell).try { |message| STDERR.puts message }
      end

      private def handle(event : Key | Event) : Nil
        case event
        in Key then @app.handle(event)
        in Event
          @app.request_quit if event.quit?
          @app.record_sample if event.tick?
        end
      end

      private def render : Nil
        width, height = @terminal.size
        state = @app.state
        canvas = Canvas.new(width, height, state.theme.base)
        Screen.new(canvas, state).draw
        @terminal.write(canvas.to_ansi(@truecolor))
      end

      private def read_input : Nil
        buffer = Bytes.new(64)
        loop do
          count = STDIN.read(buffer)
          break if count == 0
          Keys.parse(String.new(buffer[0, count])).each { |key| @events.send(key) }
        end
        @events.send(Event::Quit)
      rescue IO::Error
        @events.send(Event::Quit)
      end

      private def follow_session : Nil
        @session.run { notify(Event::Tick) }
      rescue ex
        # Never leave the fans in manual mode because of a bug.
        @session.finish
        @fatal = "fantui: stopped: #{ex.message}"
        notify(Event::Quit)
      end

      private def notify(event : Event) : Nil
        select
        when @events.send(event)
        else
        end
      end

      private def trap_signals : Nil
        Signal::WINCH.trap { notify(Event::Resize) }
        {Signal::INT, Signal::TERM, Signal::HUP, Signal::QUIT}.each do |signal|
          signal.trap { notify(Event::Quit) }
        end
      end
    end
  end
end
