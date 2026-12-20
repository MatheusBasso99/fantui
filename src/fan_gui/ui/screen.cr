module FanGui
  module UI
    # What the screen shows besides the curve itself.
    record Notice, text : String, color : TUI::RGB, expires_at : Time::Instant

    record ScreenState,
      chip : String,
      demo : Bool,
      vim_mode : Bool,
      curve : Curve,
      selected : Int32,
      status : Status,
      daemon : Bool,
      command : String?,
      notice : Notice?,
      help : Bool

    # Lays out the whole frame: title bar, the three CurveFan-style cards
    # (Fan, Temperatures, Control), the curve, and the footer.
    class Screen
      include TUI

      MIN_WIDTH  = 72
      CARD_ROWS  =  6
      MIN_HEIGHT = 1 + CARD_ROWS + ChartView::MIN_HEIGHT + 2

      def initialize(@canvas : Canvas, @state : ScreenState)
      end

      def draw : Nil
        w, h = @canvas.width, @canvas.height
        if w < MIN_WIDTH || h < MIN_HEIGHT
          draw_too_small(w, h)
          return
        end

        draw_title(w)
        draw_cards(w)
        chart = ChartView.new(@canvas, 0, 1 + CARD_ROWS, w, h - CARD_ROWS - 3)
        chart.draw(ChartView::Frame.new(
          curve: @state.curve,
          selected: @state.selected,
          active_column: status.active_column,
          temperature: status.effective_temperature,
        ))
        draw_footer(w, h)
        draw_help(w, h) if @state.help
      end

      private def status : Status
        @state.status
      end

      private def draw_too_small(w : Int32, h : Int32) : Nil
        lines = ["fangui needs a #{MIN_WIDTH}×#{MIN_HEIGHT} terminal", "(now #{w}×#{h})", "q to quit"]
        lines.each_with_index do |line, i|
          @canvas.text(Math.max((w - line.size) // 2, 0), h // 2 - 1 + i, line, Theme.fg(Theme::ORANGE))
        end
      end

      private def draw_title(w : Int32) : Nil
        x = @canvas.text(1, 0, " fangui ", Style.new(fg: Theme::INK, bg: Theme::ACCENT, bold: true))
        fans = status.fans
        info = " #{@state.chip} · #{fans.size} fan#{fans.size == 1 ? "" : "s"}"
        fans.first?.try { |fan| info += " · #{fan.min.round.to_i}–#{fan.max.round.to_i} RPM" }
        @canvas.text(x, 0, info, Theme.fg(Theme::SECONDARY))

        pills = [] of {String, RGB}
        pills << {" DEMO ", Theme::PURPLE} if @state.demo
        pills << {" DAEMON ", Theme::PURPLE} if @state.daemon
        pills << {" VIM ", Theme::PURPLE} if @state.vim_mode
        pills << {" #{state_label} ", state_color}
        right = w - 1
        pills.reverse_each do |text, color|
          right -= text.size
          @canvas.text(right, 0, text, Style.new(fg: Theme::INK, bg: color, bold: true))
          right -= 1
        end
      end

      # CurveFan's control-state tints: green = macOS, blue = curve, orange/red = attention.
      private def state_color : RGB
        case status.state
        when .curve?              then Theme::ACCENT
        when .auto?, .stopped?    then Theme::GREEN
        when .monitor?, .no_fans? then Theme::ORANGE
        else                           Theme::RED
        end
      end

      private def state_label : String
        case status.state
        when .curve?      then "CURVE #{Curve.level_label(status.level)}"
        when .auto?       then "AUTO · macOS"
        when .monitor?    then "MONITOR"
        when .guard?      then "THERMAL GUARD"
        when .no_sensors? then "NO SENSORS"
        when .no_fans?    then "NO FANS"
        when .stopped?    then "STOPPED · macOS"
        else                   "ERROR"
        end
      end

      private def draw_cards(w : Int32) : Nil
        third = w // 3
        card(0, third, "Fan") { draw_fan_card(0, third) }
        card(third, third, "Temperatures") { draw_temperature_card(third) }
        card(2 * third, w - 2 * third, "Control") { draw_control_card(2 * third) }
      end

      # A rounded card; whatever the block draws is clipped to its inside.
      private def card(x : Int32, w : Int32, title : String, &) : Nil
        @canvas.box(x, 1, w, CARD_ROWS, Theme.fg(Theme::BORDER), title, Theme.fg(Theme::SECONDARY, bold: true))
        @canvas.clip(x + 1, x + w - 2) { yield }
      end

      private def draw_fan_card(x : Int32, w : Int32) : Nil
        fans = status.fans
        if fans.empty?
          @canvas.text(x + 2, 2, "No fan detected", Theme.fg(Theme::ORANGE))
          @canvas.text(x + 2, 3, "nothing to control", Theme.fg(Theme::SECONDARY))
          return
        end

        if fans.size == 1
          fan = fans.first
          after = @canvas.text(x + 2, 2, fan.actual.round.to_i.to_s, Theme.fg(Theme::TEXT, bold: true))
          @canvas.text(after + 1, 2, "RPM", Theme.fg(Theme::SECONDARY))
          gauge(x + 2, 3, w - 4, fan)
          @canvas.text(x + 2, 4, "range #{fan.min.round.to_i}–#{fan.max.round.to_i}", Theme.fg(Theme::SECONDARY))
          @canvas.text(x + 2, 5, "mode  #{fan.mode.to_s.downcase}", Theme.fg(Theme::SECONDARY))
        else
          fans.first(4).each_with_index do |fan, i|
            label = "F#{fan.index} #{fan.actual.round.to_i.to_s.rjust(4)} "
            after = @canvas.text(x + 2, 2 + i, label, Theme.fg(Theme::TEXT, bold: true))
            gauge(after, 2 + i, x + w - 2 - after, fan)
          end
        end
      end

      private def gauge(x : Int32, y : Int32, w : Int32, fan : Fan) : Nil
        percent = " #{(fan.ratio * 100).round.to_i}%"
        bar = w - percent.size - 2
        return if bar < 3
        filled = (fan.ratio * bar).round.to_i
        @canvas.put(x, y, '▕', Theme.fg(Theme::BORDER))
        @canvas.hline(x + 1, y, filled, '█', Theme.fg(Theme::ACCENT))
        @canvas.hline(x + 1 + filled, y, bar - filled, '░', Theme.fg(Theme::GRID))
        @canvas.put(x + 1 + bar, y, '▏', Theme.fg(Theme::BORDER))
        @canvas.text(x + 2 + bar, y, percent, Theme.fg(Theme::SECONDARY))
      end

      private def draw_temperature_card(x : Int32) : Nil
        temps = status.temperatures
        row(x, 2, "CPU", temps.cpu, temps.cpu_max.try { |max| "max #{max.round.to_i}°" })
        row(x, 3, "GPU", temps.gpu)
        row(x, 4, "Memory", temps.memory)
        row(x, 5, "Curve", status.effective_temperature, "smoothed")
      end

      private def row(x : Int32, y : Int32, label : String, value : Float64?, extra : String? = nil) : Nil
        @canvas.text(x + 2, y, label, Theme.fg(Theme::SECONDARY))
        text = value ? "#{value.round(1)}°C" : "—"
        after = @canvas.text(x + 10, y, text.rjust(7), Theme.fg(Theme.temperature(value), bold: true))
        @canvas.text(after + 2, y, extra, Theme.fg(Theme::SECONDARY)) if extra
      end

      private def draw_control_card(x : Int32) : Nil
        label = Theme.fg(Theme::SECONDARY)
        @canvas.text(x + 2, 2, "State", label)
        @canvas.text(x + 10, 2, state_description, Theme.fg(state_color, bold: true))

        @canvas.text(x + 2, 3, "Now", label)
        if column = status.active_column
          now = "#{Curve.label(column)} → #{Curve.level_label(status.level)}"
          after = @canvas.text(x + 10, 3, now, Theme.fg(Theme::TEXT))
          step_down_hint.try { |hint| @canvas.text(after + 2, 3, hint, Theme.fg(Theme::SECONDARY)) }
        else
          @canvas.text(x + 10, 3, "—", label)
        end

        @canvas.text(x + 2, 4, "Target", label)
        targets = status.targets.values
        target = targets.empty? ? "— (macOS)" : targets.map { |rpm| "#{rpm.round.to_i}" }.join(" / ") + " RPM"
        @canvas.text(x + 10, 4, target, Theme.fg(Theme::TEXT))

        @canvas.text(x + 2, 5, "Editing", label)
        selected = @state.selected
        edit = "#{Curve.label(selected)} → #{Curve.level_label(@state.curve[selected])}"
        @canvas.text(x + 10, 5, edit, Theme.fg(Theme::ACCENT, bold: true))
      end

      # "Auto in 3s": the temperature already fell into a lower column whose
      # level the curve applies once Controller::STEP_DOWN_DELAY has passed.
      private def step_down_hint : String?
        lower = status.step_down_column
        wait = status.step_down_in
        return unless lower && wait
        next_level = status.curve[lower]?
        return if next_level == status.level
        "#{Curve.level_label(next_level)} in #{wait.ceil.to_i}s"
      end

      private def state_description : String
        case status.state
        when .curve?      then "fangui curve"
        when .auto?       then "macOS automatic"
        when .monitor?    then "monitor only (sudo fangui install)"
        when .guard?      then "≥#{Controller::THERMAL_GUARD.to_i}°C, macOS"
        when .no_sensors? then "no temperature, macOS"
        when .no_fans?    then "fanless Mac"
        when .stopped?    then "stopped (fangui start)"
        else                   status.error || "SMC error, macOS"
        end
      end

      private def draw_footer(w : Int32, h : Int32) : Nil
        line = h - 2
        if command = @state.command
          x = @canvas.text(1, line, command, Theme.fg(Theme::TEXT, bold: true))
          @canvas.put(x, line, '█', Theme.fg(Theme::ACCENT))
          hint = "vim · reset · help · quit    enter run · esc cancel"
          @canvas.text(w - hint.size - 1, line, hint, Theme.fg(Theme::SECONDARY)) if x + hint.size + 4 < w
        elsif notice = @state.notice
          @canvas.text(1, line, notice.text, Theme.fg(notice.color, bold: true))
        elsif error = status.error
          @canvas.text(1, line, error[0, w - 2], Theme.fg(Theme::RED))
        end

        quit = @state.daemon ? "quit (curve keeps running)" : "quit"
        keys = if @state.vim_mode
                 [{"h/l", "temperature"}, {"k/j", "power"}, {"0/$", "first/last"}, {": /", "command"}, {"q", quit}]
               else
                 [{"←/→", "temperature"}, {"↑/↓", "power"}, {"/", "command"}, {"q", quit}]
               end
        x = 1
        keys.each do |key, action|
          x = @canvas.text(x, h - 1, key, Theme.fg(Theme::ACCENT, bold: true))
          x = @canvas.text(x + 1, h - 1, action, Theme.fg(Theme::SECONDARY)) + 3
        end
      end

      private def draw_help(w : Int32, h : Int32) : Nil
        lines = [
          {"←/→   (vim: h/l)", "choose a temperature column"},
          {"↑/↓   (vim: k/j)", "fan power for it: Auto, 10% … 100%"},
          {"Home/End (vim: 0/$)", "first / last column"},
          {"/vim", "toggle vim mode (saved)"},
          {"/reset", "restore the default curve"},
          {"/quit  or  q", "quit (fans go back to macOS)"},
          {"", ""},
          {"Auto", "macOS controls the fan for that column"},
          {"10–100%", "share of the fan's RPM range (min → max)"},
          {"Curve temp", "hotter of CPU/GPU average, smoothed"},
        ]
        box_w = Math.min(64, w - 4)
        box_h = lines.size + 4
        x = (w - box_w) // 2
        y = Math.max((h - box_h) // 2, 0)
        box_h.times { |row| @canvas.hline(x, y + row, box_w, ' ', Style.new(bg: Theme::INK)) }
        @canvas.box(x, y, box_w, box_h, Style.new(fg: Theme::ACCENT, bg: Theme::INK), "Help", Style.new(fg: Theme::ACCENT, bg: Theme::INK, bold: true))
        lines.each_with_index do |(key, text), i|
          @canvas.text(x + 2, y + 2 + i, key, Style.new(fg: Theme::ACCENT, bg: Theme::INK, bold: true))
          @canvas.text(x + 24, y + 2 + i, text[0, Math.max(box_w - 26, 0)], Style.new(fg: Theme::TEXT, bg: Theme::INK))
        end
      end
    end
  end
end
