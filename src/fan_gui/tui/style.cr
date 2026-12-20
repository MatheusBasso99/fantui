module FanGui
  module TUI
    record RGB, r : UInt8, g : UInt8, b : UInt8 do
      def self.hex(value : Int32) : RGB
        new((value >> 16).to_u8!, (value >> 8).to_u8!, value.to_u8!)
      end

      # Nearest color in the xterm 256-color palette, for terminals
      # without 24-bit color (or when `sudo` dropped $COLORTERM).
      def xterm256 : Int32
        cube = ->(v : UInt8) { v < 48 ? 0 : (v < 115 ? 1 : (v.to_i - 35) // 40) }
        levels = [0, 95, 135, 175, 215, 255]
        cr, cg, cb = cube.call(r), cube.call(g), cube.call(b)
        cube_index = 16 + 36 * cr + 6 * cg + cb
        cube_error = distance(levels[cr], levels[cg], levels[cb])

        average = (r.to_i + g.to_i + b.to_i) // 3
        gray = average > 238 ? 23 : ((average - 3) // 10).clamp(0, 23)
        gray_level = 8 + gray * 10
        gray_error = distance(gray_level, gray_level, gray_level)

        gray_error < cube_error ? 232 + gray : cube_index
      end

      private def distance(red : Int32, green : Int32, blue : Int32) : Int32
        (red - r.to_i) ** 2 + (green - g.to_i) ** 2 + (blue - b.to_i) ** 2
      end
    end

    record Style, fg : RGB? = nil, bg : RGB? = nil, bold : Bool = false, dim : Bool = false do
      def with(fg : RGB? = self.fg, bg : RGB? = self.bg, bold : Bool = self.bold, dim : Bool = self.dim) : Style
        Style.new(fg, bg, bold, dim)
      end

      def sgr(truecolor : Bool) : String
        String.build do |io|
          io << "\e[0"
          io << ";1" if bold
          io << ";2" if dim
          fg.try { |color| io << (truecolor ? ";38;2;#{color.r};#{color.g};#{color.b}" : ";38;5;#{color.xterm256}") }
          bg.try { |color| io << (truecolor ? ";48;2;#{color.r};#{color.g};#{color.b}" : ";48;5;#{color.xterm256}") }
          io << 'm'
        end
      end
    end

    # Palette taken from CurveFan's SwiftUI look (macOS dark-mode system
    # colors): accent-blue curve, secondary-gray grid and labels, green /
    # orange / red for temperatures and control state.
    module Theme
      ACCENT    = RGB.hex(0x0A84FF)
      GREEN     = RGB.hex(0x30D158)
      ORANGE    = RGB.hex(0xFF9F0A)
      RED       = RGB.hex(0xFF453A)
      PURPLE    = RGB.hex(0xBF5AF2)
      TEXT      = RGB.hex(0xF2F2F7)
      SECONDARY = RGB.hex(0x8E8E93)
      BORDER    = RGB.hex(0x48484A)
      GRID      = RGB.hex(0x2C2C2E)
      INK       = RGB.hex(0x1C1C1E)
      # accent at 14% / 24% over a dark background (CurveFan's area fill).
      AREA     = RGB.hex(0x172839)
      SELECTED = RGB.hex(0x18344F)

      PLAIN = Style.new

      def self.fg(color : RGB, bold = false) : Style
        Style.new(fg: color, bold: bold)
      end

      # CurveFan's `TempFormatter.color(for:)`.
      def self.temperature(value : Float64?) : RGB
        return SECONDARY unless value
        return GREEN if value < 50
        return ORANGE if value < 80
        RED
      end

      def self.truecolor? : Bool
        colorterm = ENV["COLORTERM"]?.to_s.downcase
        return true if colorterm.in?("truecolor", "24bit")
        term = "#{ENV["TERM"]?} #{ENV["TERM_PROGRAM"]?}".downcase
        %w[ghostty kitty wezterm iterm alacritty direct vscode].any? { |name| term.includes?(name) }
      end
    end
  end
end
