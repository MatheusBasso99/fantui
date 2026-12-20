module Fangui
  module TUI
    enum KeyCode
      Char
      Up
      Down
      Left
      Right
      Home
      End
      PageUp
      PageDown
      Enter
      Escape
      Backspace
      Tab
      CtrlC
      CtrlD
      Unknown
    end

    record Key, code : KeyCode, char : Char? = nil do
      def char?(value : Char) : Bool
        code.char? && char == value
      end
    end

    # Turns raw terminal input into keys (arrows arrive as escape sequences).
    module Keys
      extend self

      def parse(data : String) : Array(Key)
        chars = data.chars
        keys = [] of Key
        index = 0
        while index < chars.size
          if chars[index] == '\e'
            key, index = escape(chars, index + 1)
            keys << key
          else
            keys << plain(chars[index])
            index += 1
          end
        end
        keys
      end

      private def plain(char : Char) : Key
        case char
        when '\r', '\n'     then Key.new(KeyCode::Enter)
        when '\u007f', '\b' then Key.new(KeyCode::Backspace)
        when '\t'           then Key.new(KeyCode::Tab)
        when '\u0003'       then Key.new(KeyCode::CtrlC)
        when '\u0004'       then Key.new(KeyCode::CtrlD)
        else
          char.control? ? Key.new(KeyCode::Unknown) : Key.new(KeyCode::Char, char)
        end
      end

      # Reads the rest of an escape sequence starting at `index` (just after
      # the ESC); a bare ESC is the Escape key. Returns the key and the index
      # of the first char after the sequence.
      private def escape(chars : Array(Char), index : Int32) : {Key, Int32}
        intro = chars[index]?
        return {Key.new(KeyCode::Escape), index} unless intro == '[' || intro == 'O'
        index += 1

        params = String.build do |io|
          while (char = chars[index]?) && (char.ascii_number? || char == ';')
            io << char
            index += 1
          end
        end
        return {Key.new(KeyCode::Escape), index} unless final = chars[index]?

        {csi(final, params), index + 1}
      end

      private def csi(final : Char, params : String) : Key
        case final
        when 'A' then Key.new(KeyCode::Up)
        when 'B' then Key.new(KeyCode::Down)
        when 'C' then Key.new(KeyCode::Right)
        when 'D' then Key.new(KeyCode::Left)
        when 'H' then Key.new(KeyCode::Home)
        when 'F' then Key.new(KeyCode::End)
        when '~'
          case params.split(';').first?
          when "1", "7" then Key.new(KeyCode::Home)
          when "4", "8" then Key.new(KeyCode::End)
          when "5"      then Key.new(KeyCode::PageUp)
          when "6"      then Key.new(KeyCode::PageDown)
          else               Key.new(KeyCode::Unknown)
          end
        else
          Key.new(KeyCode::Unknown)
        end
      end
    end
  end
end
