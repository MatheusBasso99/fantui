module Fantui
  module TUI
    # A grid of styled cells, drawn off-screen and then sent to the
    # terminal in one write (no flicker).
    class Canvas
      record Cell, char : Char, style : Style

      getter width : Int32
      getter height : Int32

      @clip : {Int32, Int32}?

      # `base` is the style of an empty cell (a theme's background).
      def initialize(@width : Int32, @height : Int32, base : Style = Theme::PLAIN)
        @cells = Array(Cell).new(@width * @height, Cell.new(' ', base))
      end

      # Draws inside the block only land between columns `left` and `right`.
      def clip(left : Int32, right : Int32, &) : Nil
        previous = @clip
        @clip = {left, right}
        yield
      ensure
        @clip = previous
      end

      def [](x : Int32, y : Int32) : Cell
        @cells[y * @width + x]
      end

      def inside?(x : Int32, y : Int32) : Bool
        0 <= x < @width && 0 <= y < @height
      end

      def put(x : Int32, y : Int32, char : Char, style : Style = Theme::PLAIN) : Nil
        return unless inside?(x, y)
        if clip = @clip
          return unless clip[0] <= x <= clip[1]
        end
        @cells[y * @width + x] = Cell.new(char, keep_background(x, y, style))
      end

      # Writes a string; returns the column right after it.
      def text(x : Int32, y : Int32, string : String, style : Style = Theme::PLAIN) : Int32
        string.each_char_with_index { |char, i| put(x + i, y, char, style) }
        x + string.size
      end

      def hline(x : Int32, y : Int32, length : Int32, char : Char, style : Style) : Nil
        length.times { |i| put(x + i, y, char, style) }
      end

      def vline(x : Int32, y : Int32, length : Int32, char : Char, style : Style) : Nil
        length.times { |i| put(x, y + i, char, style) }
      end

      # Tints the background of an area, keeping what is drawn there.
      def tint(x : Int32, y : Int32, w : Int32, h : Int32, color : RGB) : Nil
        h.times do |row|
          w.times do |column|
            next unless inside?(x + column, y + row)
            index = (y + row) * @width + x + column
            cell = @cells[index]
            @cells[index] = Cell.new(cell.char, cell.style.with(bg: color))
          end
        end
      end

      # Rounded box like CurveFan's cards, with an optional title in the top border.
      def box(x : Int32, y : Int32, w : Int32, h : Int32, style : Style,
              title : String? = nil, title_style : Style = style) : Nil
        return if w < 2 || h < 2
        put(x, y, '╭', style)
        put(x + w - 1, y, '╮', style)
        put(x, y + h - 1, '╰', style)
        put(x + w - 1, y + h - 1, '╯', style)
        hline(x + 1, y, w - 2, '─', style)
        hline(x + 1, y + h - 1, w - 2, '─', style)
        vline(x, y + 1, h - 2, '│', style)
        vline(x + w - 1, y + 1, h - 2, '│', style)
        if title && w > 6
          label = " #{title} "
          text(x + 2, y, label[0, w - 4], title_style)
        end
      end

      def to_ansi(truecolor : Bool) : String
        String.build do |io|
          io << "\e[?2026h" # synchronized update: the frame appears at once
          @height.times do |y|
            io << "\e[" << y + 1 << ";1H"
            current : Style? = nil
            @width.times do |x|
              cell = self[x, y]
              unless cell.style == current
                io << cell.style.sgr(truecolor)
                current = cell.style
              end
              io << cell.char
            end
            io << "\e[0m"
          end
          io << "\e[?2026l"
        end
      end

      # The frame as plain text, one string per row (for specs).
      def to_lines : Array(String)
        Array(String).new(@height) do |y|
          String.build { |io| @width.times { |x| io << self[x, y].char } }
        end
      end

      private def keep_background(x : Int32, y : Int32, style : Style) : Style
        return style if style.bg
        background = @cells[y * @width + x].style.bg
        background ? style.with(bg: background) : style
      end
    end
  end
end
