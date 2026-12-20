module Fantui
  module TUI
    lib LibTerm
      TIOCGWINSZ = 0x40087468_u64

      struct Winsize
        ws_row : UInt16
        ws_col : UInt16
        ws_xpixel : UInt16
        ws_ypixel : UInt16
      end

      fun ioctl(fd : LibC::Int, request : LibC::ULong, ...) : LibC::Int
    end

    # Raw mode + alternate screen, restored exactly as found on `leave`.
    class Terminal
      @saved : LibC::Termios?
      @active = false

      def initialize(@input : IO::FileDescriptor = STDIN, @output : IO::FileDescriptor = STDOUT)
      end

      def tty? : Bool
        @input.tty? && @output.tty?
      end

      def enter : Nil
        return if @active
        termios = uninitialized LibC::Termios
        if LibC.tcgetattr(@input.fd, pointerof(termios)) == 0
          @saved = termios
          raw = termios
          LibC.cfmakeraw(pointerof(raw))
          LibC.tcsetattr(@input.fd, LibC::TCSANOW, pointerof(raw))
        end
        @active = true
        # Alternate screen, hidden cursor, no line wrap.
        write("\e[?1049h\e[?25l\e[?7l\e[2J")
      end

      def leave : Nil
        return unless @active
        @active = false
        write("\e[0m\e[?7h\e[?25h\e[?1049l")
        if saved = @saved
          original : LibC::Termios = saved
          LibC.tcsetattr(@input.fd, LibC::TCSANOW, pointerof(original))
        end
      end

      def size : {Int32, Int32}
        ws = LibTerm::Winsize.new
        if LibTerm.ioctl(@output.fd, LibTerm::TIOCGWINSZ, pointerof(ws)) == 0 && ws.ws_col > 0
          {ws.ws_col.to_i, ws.ws_row.to_i}
        else
          {ENV["COLUMNS"]?.try(&.to_i?) || 100, ENV["LINES"]?.try(&.to_i?) || 32}
        end
      end

      def write(data : String) : Nil
        @output.print(data)
        @output.flush
      rescue IO::Error
        # The terminal went away (e.g. SIGHUP); nothing left to draw on.
      end
    end
  end
end
