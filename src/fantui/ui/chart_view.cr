module Fantui
  module UI
    # Draws the step-shaped fan curve: fan power (Auto, 10% .. 100%) on the
    # Y axis, temperature on the X axis.
    #
    # The X axis is a ruler: each label's tick sits at its own temperature,
    # which is the upper end of its column (`40°C` covers 30-40°C), so the
    # curve steps exactly at a tick and the temperature marker is linear.
    #
    #   100% ┤                        ┏━━━━━●━━━━━●
    #    ...                    ┏━━━━━●
    #   Auto ┤━━━━━○━━━━━○━━━━━●┛
    #        ╰─────┬─────┬─────┬─────┬─ ...
    #            <30°C  40°C  50°C  60°C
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

      def initialize(@canvas : Canvas, @x : Int32, @y : Int32, @w : Int32, @h : Int32,
                     @theme : Palette = Theme::DEFAULT)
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

      # Where a column's label, tick and point sit: its last cell, the upper
      # end of its temperature range.
      def tick_x(column : Int32) : Int32
        column_end(column)
      end

      # Where a temperature sits on the axis: exactly on a tick at that
      # tick's temperature, linear in between. The first column starts at
      # 20°C and the open-ended last one is drawn up to 110°C.
      def temperature_x(temperature : Float64) : Int32
        column = Curve.column_of(temperature)
        from_t, to_t = column_range(column)
        from_x = column.zero? ? @left : tick_x(column - 1)
        fraction = ((temperature - from_t) / (to_t - from_t)).clamp(0.0, 1.0)
        (from_x + (tick_x(column) - from_x) * fraction).round.to_i.clamp(@left + 1, @right - 1)
      end

      private def column_range(column : Int32) : {Float64, Float64}
        thresholds = Curve::THRESHOLDS
        upper = column < thresholds.size ? thresholds[column] : thresholds.last + 10
        {upper - 10.0, upper.to_f}
      end

      private def row_for(level : Int32?) : Int32
        level_row(Curve::LEVELS.index(level) || 0)
      end

      private def draw_backgrounds(frame : Frame) : Nil
        Curve::COLUMNS.times do |column|
          next unless frame.curve[column]
          row = row_for(frame.curve[column])
          @canvas.tint(column_start(column), row + 1, column_end(column) - column_start(column) + 1,
            @inner_bottom - row, @theme.area)
        end
        start = column_start(frame.selected)
        @canvas.tint(start, @inner_top, column_end(frame.selected) - start + 1,
          @inner_bottom - @inner_top + 1, @theme.selected)
      end

      private def draw_grid : Nil
        grid = Theme.fg(@theme.grid)
        Curve::LEVELS.size.times do |index|
          @canvas.hline(@left + 1, level_row(index), @inner_width, '┈', grid)
        end
      end

      private def draw_border(frame : Frame) : Nil
        border = Theme.fg(@theme.border)
        @canvas.box(@left, @top, @right - @left + 1, @bottom - @top + 1, border,
          "Fan curve", Theme.fg(@theme.dim))

        selected_level = frame.curve[frame.selected]
        Curve::LEVELS.each_with_index do |level, index|
          row = level_row(index)
          @canvas.put(@left, row, '┤', border)
          style = level == selected_level ? Theme.fg(@theme.accent, bold: true) : Theme.fg(@theme.dim)
          label = Curve.level_label(level)
          @canvas.text(@left - 1 - label.size, row, label, style)
        end

        Curve::COLUMNS.times { |column| draw_column_label(column, frame, border) }
      end

      private def draw_column_label(column : Int32, frame : Frame, border : Style) : Nil
        tick = tick_x(column)
        @canvas.put(tick, @bottom, '┬', border)
        label = Curve.label(column)
        # Narrow columns: every label loses its unit, or the last two would touch.
        label = label.sub("°C", "") if @inner_width // Curve::COLUMNS < 8
        style = if column == frame.selected
                  @theme.pill(@theme.accent)
                elsif column == frame.active_column
                  Theme.fg(@theme.temperature(frame.temperature), bold: true)
                else
                  Theme.fg(@theme.dim)
                end
        start = (tick - (label.size - 1) // 2).clamp(@x, @right - label.size + 1)
        @canvas.text(start, @bottom + 1, label, style)
      end

      # A vertical guide where the current temperature sits, with its value above the chart.
      private def draw_marker(temperature : Float64?) : Nil
        return unless temperature
        x = temperature_x(temperature)
        color = @theme.temperature(temperature)
        (@inner_top..@inner_bottom).each do |row|
          @canvas.put(x, row, '┊', Theme.fg(color))
        end
        @canvas.put(x, @top, '▼', Theme.fg(color, bold: true))
        label = "#{temperature.round(1)}°C"
        start = (x - label.size // 2).clamp(@left, @right - label.size + 1)
        @canvas.text(start, @y, label, Theme.fg(color, bold: true))
      end

      # Each column's level runs across its range; the riser to the next
      # level stands on the tick where the range ends.
      private def draw_line(curve : Curve) : Nil
        line = Theme.fg(@theme.accent, bold: true)
        Curve::COLUMNS.times do |column|
          row = row_for(curve[column])
          start = column_start(column)
          finish = tick_x(column)
          following = column + 1 < Curve::COLUMNS ? row_for(curve[column + 1]) : row
          if following == row
            @canvas.hline(start, row, finish - start + 1, '━', line)
          else
            @canvas.hline(start, row, finish - start, '━', line)
            step(finish, row, following, line)
          end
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
          tick = tick_x(column)
          if column == frame.selected
            @canvas.put(tick, row, '◉', Theme.fg(@theme.text, bold: true))
            draw_point_label(frame.curve, column, row, tick)
          else
            @canvas.put(tick, row, level ? '●' : '○', Theme.fg(@theme.accent, bold: true))
          end
        end
      end

      # The selected level, above its point (below at the top row). The point
      # sits where the riser to the next level starts; if the label would
      # cover the riser, it moves left, into the column's own range.
      private def draw_point_label(curve : Curve, column : Int32, row : Int32, tick : Int32) : Nil
        label = Curve.level_label(curve[column])
        label_row = row - 1 >= @inner_top ? row - 1 : row + 1
        following = column + 1 < Curve::COLUMNS ? row_for(curve[column + 1]) : row
        covers_riser = following != row && (label_row < row) == (following < row)
        start = covers_riser ? tick - label.size : tick - (label.size - 1) // 2
        @canvas.text(start.clamp(@left + 1, @right - label.size), label_row, label,
          Theme.fg(@theme.text, bold: true))
      end
    end
  end
end
