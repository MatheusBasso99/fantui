module Fangui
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

      # This color moved `amount` (0..1) of the way towards `other`.
      def mix(other : RGB, amount : Float64) : RGB
        blend = ->(from : UInt8, to : UInt8) { (from.to_f + (to.to_f - from.to_f) * amount).round.clamp(0.0, 255.0).to_u8 }
        RGB.new(blend.call(r, other.r), blend.call(g, other.g), blend.call(b, other.b))
      end

      # WCAG relative luminance (0 = black, 1 = white).
      def luminance : Float64
        linear = ->(value : UInt8) do
          channel = value / 255.0
          channel <= 0.03928 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4
        end
        0.2126 * linear.call(r) + 0.7152 * linear.call(g) + 0.0722 * linear.call(b)
      end

      # WCAG contrast ratio against `other` (1 = same, 21 = black on white).
      def contrast(other : RGB) : Float64
        lighter, darker = {luminance, other.luminance}.minmax.reverse
        (lighter + 0.05) / (darker + 0.05)
      end

      # Hue in degrees (0 = red, 120 = green, 240 = blue); 0 for grays.
      def hue : Float64
        high, low = {r, g, b}.max.to_f, {r, g, b}.min.to_f
        delta = high - low
        return 0.0 if delta.zero?
        sector = if high == r
                   ((g.to_f - b.to_f) / delta) % 6
                 elsif high == g
                   (b.to_f - r.to_f) / delta + 2
                 else
                   (r.to_f - g.to_f) / delta + 4
                 end
        sector * 60
      end

      def saturation : Float64
        high = {r, g, b}.max.to_f
        high.zero? ? 0.0 : (high - {r, g, b}.min) / high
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

    # What a message or a state means; every theme gives it a color.
    enum Tone
      Ok
      Warn
      Error
      Special
    end

    # The colors of one theme. `bg` is `nil` when the terminal's own
    # background shows through (the classic fangui look).
    record Palette,
      id : String,
      name : String,
      bg : RGB?,
      panel : RGB, # background of overlays (help, pickers)
      text : RGB,
      dim : RGB, # labels and secondary text
      border : RGB,
      grid : RGB,
      accent : RGB,  # the curve, keys, the selection
      ok : RGB,      # cool temperatures, macOS in control
      warn : RGB,    # warm temperatures, attention
      hot : RGB,     # hot temperatures, errors
      special : RGB, # mode badges
      area : RGB,    # fill under the curve
      selected : RGB do
      # The style every cell starts with.
      def base : Style
        Style.new(bg: bg)
      end

      # CurveFan's `TempFormatter.color(for:)`.
      def temperature(value : Float64?) : RGB
        return dim unless value
        return ok if value < 50
        return warn if value < 80
        hot
      end

      def tone(tone : Tone) : RGB
        case tone
        in .ok?      then ok
        in .warn?    then warn
        in .error?   then hot
        in .special? then special
        end
      end

      # Text color that reads best on top of a filled `color`.
      def on(color : RGB) : RGB
        {bg || panel, text}.max_by(&.contrast(color))
      end

      # A filled badge.
      def pill(color : RGB) : Style
        Style.new(fg: on(color), bg: color, bold: true)
      end

      # Text inside an overlay.
      def overlay(color : RGB = text, bold = false) : Style
        Style.new(fg: color, bg: panel, bold: bold)
      end
    end

    module Theme
      PLAIN = Style.new

      # The classic look, taken from CurveFan's SwiftUI palette (macOS
      # dark-mode system colors) on the terminal's own background.
      DEFAULT = Palette.new(
        id: "fangui", name: "fangui", bg: nil,
        panel: RGB.hex(0x1C1C1E), text: RGB.hex(0xF2F2F7), dim: RGB.hex(0x8E8E93),
        border: RGB.hex(0x48484A), grid: RGB.hex(0x2C2C2E), accent: RGB.hex(0x0A84FF),
        ok: RGB.hex(0x30D158), warn: RGB.hex(0xFF9F0A), hot: RGB.hex(0xFF453A),
        special: RGB.hex(0xBF5AF2),
        # accent at 14% / 24% over a dark background (CurveFan's area fill).
        area: RGB.hex(0x172839), selected: RGB.hex(0x18344F))

      def self.fg(color : RGB, bold = false) : Style
        Style.new(fg: color, bold: bold)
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
