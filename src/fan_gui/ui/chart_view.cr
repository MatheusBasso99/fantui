module FanGui
  module UI
    # Draws the step-shaped fan curve: fan power (Auto, 10% .. 100%) on the
    # Y axis, temperature columns (<30°C .. 100°C<) on the X axis.
    #
    #   100% ┤                                    ┏━━━━━●━━━━
    #    ...                           ┏━━━━━●━━━━┛
    #   Auto ┤━━○━━━━━○━━━━━○━━━━━┛
    #        ╰──┬─────┬─────┬─────┬── ...
    #         <30°C  40°C  50°C  60°C
    class ChartView
      LABEL_WIDTH =  5 # "100%" plus a space
      MIN_HEIGHT  = 15
      MIN_WIDTH   = 50

      record Frame, curve : Curve, selected : Int32, active_column : Int32?,
        temperature : Float64?

      include TUI

      def self.fits?(w : Int32, h : Int32) : Bool
        w >= MIN_WIDTH && h >= MIN_HEIGHT
      end

      def initialize(@canvas : Canvas, @x : Int32, @y : Int32, @w : Int32, @h : Int32)
        @left = @x + LABEL_WIDTH # left border column
        @right = @x + @w - 1     # right border column
        @top = @y + 1            # top border row (row @y holds the marker label)
        @bottom = @y + @h - 2    # bottom border row (row below holds X labels)
        @inner_width = @right - @left - 1
        @inner_top = @top + 1
        @inner_bottom = @bottom - 1
        inner_height = @inner_bottom - @inner_top + 1
        # Same number of rows between every level, leftover rows split as margins.
        @level_step = Math.max((inner_height - 1) // 10, 1).as(Int32)
        @auto_row = (@inner_bottom - (inner_height - (@level_step * 10 + 1)) // 2).as(Int32)
      end

      def draw(frame : Frame) : Nil
        draw_backgrounds(frame)
        draw_grid
        draw_border(frame)
        draw_marker(frame.temperature)
        draw_line(frame.curve)
        draw_points(frame)
      end

      # Screen row of a level (index 0 = Auto, 10 = 100%).
      def level_row(level_index : Int32) : Int32
        @auto_row - level_index * @level_step
      end

      def column_start(column : Int32) : Int32
        @left + 1 + column * @inner_width // Curve::COLUMNS
      end

      def column_end(column : Int32) : Int32
        @left + (column + 1) * @inner_width // Curve::COLUMNS
      end

      def column_center(column : Int32) : Int32
        (column_start(column) + column_end(column)) // 2
      end

      private def row_for(level : Int32?) : Int32
        level_row(Curve::LEVELS.index(level) || 0)
      end

      private def draw_backgrounds(frame : Frame) : Nil
        Curve::COLUMNS.times do |column|
          next unless frame.curve[column]
          row = row_for(frame.curve[column])
          @canvas.tint(column_start(column), row + 1, column_end(column) - column_start(column) + 1,
            @inner_bottom - row, Theme::AREA)
        end
        start = column_start(frame.selected)
        @canvas.tint(start, @inner_top, column_end(frame.selected) - start + 1,
          @inner_bottom - @inner_top + 1, Theme::SELECTED)
      end

      private def draw_grid : Nil
        grid = Theme.fg(Theme::GRID)
        Curve::LEVELS.size.times do |index|
          @canvas.hline(@left + 1, level_row(index), @inner_width, '┈', grid)
        end
      end

      private def draw_border(frame : Frame) : Nil
        border = Theme.fg(Theme::BORDER)
        @canvas.box(@left, @top, @right - @left + 1, @bottom - @top + 1, border,
          "Fan curve", Theme.fg(Theme::SECONDARY))

        selected_level = frame.curve[frame.selected]
        Curve::LEVELS.each_with_index do |level, index|
          row = level_row(index)
          @canvas.put(@left, row, '┤', border)
          style = level == selected_level ? Theme.fg(Theme::ACCENT, bold: true) : Theme.fg(Theme::SECONDARY)
          label = Curve.level_label(level)
          @canvas.text(@left - 1 - label.size, row, label, style)
        end

        Curve::COLUMNS.times { |column| draw_column_label(column, frame, border) }
      end

      private def draw_column_label(column : Int32, frame : Frame, border : Style) : Nil
        center = column_center(column)
        @canvas.put(center, @bottom, '┬', border)
        label = Curve.label(column)
        label = label.sub("°C", "") if column_end(column) - column_start(column) + 1 < label.size + 1
        style = if column == frame.selected
                  Style.new(fg: Theme::INK, bg: Theme::ACCENT, bold: true)
                elsif column == frame.active_column
                  Theme.fg(Theme.temperature(frame.temperature), bold: true)
                else
                  Theme.fg(Theme::SECONDARY)
                end
        @canvas.text(center - (label.size - 1) // 2, @bottom + 1, label, style)
      end

      # A vertical guide where the current temperature sits, with its value above the chart.
      private def draw_marker(temperature : Float64?) : Nil
        return unless temperature
        x = temperature_x(temperature)
        color = Theme.temperature(temperature)
        (@inner_top..@inner_bottom).each do |row|
          @canvas.put(x, row, '┊', Theme.fg(color))
        end
        @canvas.put(x, @top, '▼', Theme.fg(color, bold: true))
        label = "#{temperature.round(1)}°C"
        start = (x - label.size // 2).clamp(@left, @right - label.size + 1)
        @canvas.text(start, @y, label, Theme.fg(color, bold: true))
      end

      # Continuous position of a temperature inside its column.
      private def temperature_x(temperature : Float64) : Int32
        column = Curve::THRESHOLDS.index { |limit| temperature <= limit } || Curve::COLUMNS - 1
        upper = column < Curve::THRESHOLDS.size ? Curve::THRESHOLDS[column].to_f : Curve::THRESHOLDS.last + 10.0
        fraction = (1.0 - (upper - temperature) / 10.0).clamp(0.0, 1.0)
        start = column_start(column)
        start + ((column_end(column) - start) * fraction).round.to_i
      end

      private def draw_line(curve : Curve) : Nil
        line = Theme.fg(Theme::ACCENT, bold: true)
        previous : Int32? = nil
        Curve::COLUMNS.times do |column|
          row = row_for(curve[column])
          start = column_start(column)
          if previous && previous != row
            step(start, previous, row, line)
            start += 1
          end
          @canvas.hline(start, row, column_end(column) - start + 1, '━', line)
          previous = row
        end
      end

      private def step(x : Int32, from : Int32, to : Int32, style : Style) : Nil
        going_up = to < from
        @canvas.put(x, from, going_up ? '┛' : '┓', style)
        ((Math.min(from, to) + 1)...Math.max(from, to)).each { |row| @canvas.put(x, row, '┃', style) }
        @canvas.put(x, to, going_up ? '┏' : '┗', style)
      end

      private def draw_points(frame : Frame) : Nil
        Curve::COLUMNS.times do |column|
          level = frame.curve[column]
          row = row_for(level)
          center = column_center(column)
          if column == frame.selected
            @canvas.put(center, row, '◉', Theme.fg(Theme::TEXT, bold: true))
            label = Curve.level_label(level)
            label_row = row - 1 >= @inner_top ? row - 1 : row + 1
            @canvas.text(center - (label.size - 1) // 2, label_row, label, Theme.fg(Theme::TEXT, bold: true))
          else
            @canvas.put(center, row, level ? '●' : '○', Theme.fg(Theme::ACCENT, bold: true))
          end
        end
      end
    end
  end
end
