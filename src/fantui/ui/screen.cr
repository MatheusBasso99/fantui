module Fantui
  module UI
    # What the screen shows besides the curve itself.
    record Notice, text : String, tone : TUI::Tone, expires_at : Time::Instant

    # One point of the history: curve temperature (°C) and fan speed (0..1 of its range).
    record Sample, temperature : Float64?, fan : Float64?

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
      help : Bool,
      theme : TUI::Palette = TUI::Theme::DEFAULT,
      layout : Layout = Layout::Default,
      picker : Picker? = nil,
      history : Deque(Sample) = Deque(Sample).new

    # Lays out the whole frame for the chosen layout: title bar, the three
    # CurveFan-style cards (Fan, Temperatures, Control), the curve, the
    # history and the footer, plus the overlays (help, pickers).
    class Screen
      include TUI

      CARD_ROWS    =  6
      HISTORY_ROWS =  4
      SIDE_WIDTH   = 32
      MIN_WIDTH    = 72
      MIN_HEIGHT   = 1 + CARD_ROWS + ChartView::MIN_HEIGHT + 2
      BARS         = " ▁▂▃▄▅▆▇█".chars

      # The smallest terminal a layout fits in.
      def self.min_size(layout : Layout) : {Int32, Int32}
        chart = ChartView::MIN_HEIGHT
        case layout
        in .default? then {MIN_WIDTH, MIN_HEIGHT}
        in .full?    then {MIN_WIDTH, MIN_HEIGHT + HISTORY_ROWS}
        in .curve?   then {60, 1 + chart + 2}
        in .compact? then {MIN_WIDTH, 2 + chart + 2}
        in .side?    then {MIN_WIDTH + SIDE_WIDTH, 1 + 3 * CARD_ROWS + 2}
        in .stats?   then {MIN_WIDTH, 1 + CARD_ROWS + 6 + 2}
        in .zen?     then {ChartView::MIN_WIDTH, chart + 1}
        end
      end

      def initialize(@canvas : Canvas, @state : ScreenState)
      end

      def draw : Nil
        w, h = @canvas.width, @canvas.height
        need_w, need_h = Screen.min_size(layout)
        if w < need_w || h < need_h
          draw_too_small(w, h, need_w, need_h)
        else
          draw_layout(w, h)
        end

        if picker = @state.picker
          draw_picker(w, h, picker)
        elsif @state.help
          draw_help(w, h)
        end
      end

      private def status : Status
        @state.status
      end

      private def theme : Palette
        @state.theme
      end

      private def layout : Layout
        @state.layout
      end

      private def fg(color : RGB, bold = false) : Style
        Theme.fg(color, bold)
      end

      private def draw_layout(w : Int32, h : Int32) : Nil
        case layout
        in .default?
          draw_title(w)
          draw_cards(1, w)
          draw_chart(0, 1 + CARD_ROWS, w, h - CARD_ROWS - 3)
          draw_footer(w, h)
        in .full?
          draw_title(w)
          draw_cards(1, w)
          draw_chart(0, 1 + CARD_ROWS, w, h - CARD_ROWS - 3 - HISTORY_ROWS)
          draw_history(0, h - 2 - HISTORY_ROWS, w, HISTORY_ROWS)
          draw_footer(w, h)
        in .curve?
          draw_title(w)
          draw_chart(0, 1, w, h - 3)
          draw_footer(w, h)
        in .compact?
          draw_title(w)
          draw_summary(1, w)
          draw_chart(0, 2, w, h - 4)
          draw_footer(w, h)
        in .side?
          side = Math.min(w // 3, w - MIN_WIDTH).clamp(SIDE_WIDTH, 42)
          draw_title(w)
          draw_chart(0, 1, w - side, h - 3)
          card(w - side, 1, side, "Fan") { draw_fan_card(w - side, 1, side) }
          card(w - side, 1 + CARD_ROWS, side, "Temperatures") { draw_temperature_card(w - side, 1 + CARD_ROWS) }
          card(w - side, 1 + 2 * CARD_ROWS, side, control_title) { draw_control_card(w - side, 1 + 2 * CARD_ROWS) }
          draw_footer(w, h)
        in .stats?
          draw_title(w)
          draw_cards(1, w)
          draw_history(0, 1 + CARD_ROWS, w, h - CARD_ROWS - 3)
          draw_footer(w, h)
        in .zen?
          draw_chart(0, 0, w, h - 1)
          draw_message(w, h - 1)
        end
      end

      private def draw_chart(x : Int32, y : Int32, w : Int32, h : Int32) : Nil
        ChartView.new(@canvas, x, y, w, h, theme).draw(ChartView::Frame.new(
          curve: @state.curve,
          selected: @state.selected,
          active_column: status.active_column,
          temperature: status.effective_temperature,
        ))
      end

      private def draw_too_small(w : Int32, h : Int32, need_w : Int32, need_h : Int32) : Nil
        lines = ["fantui needs a #{need_w}×#{need_h} terminal", "(now #{w}×#{h}, layout #{layout.id})",
                 "/layout for a smaller one · q to quit"]
        lines.each_with_index do |line, i|
          @canvas.text(Math.max((w - line.size) // 2, 0), h // 2 - 1 + i, line, fg(theme.warn))
        end
        draw_message(w, h - 1) if h > 4
      end

      private def draw_title(w : Int32) : Nil
        x = @canvas.text(1, 0, " fantui ", theme.pill(theme.accent))
        fans = status.fans
        info = " #{@state.chip} · #{fans.size} fan#{fans.size == 1 ? "" : "s"}"
        fans.first?.try { |fan| info += " · #{fan.min.round.to_i}–#{fan.max.round.to_i} RPM" }
        @canvas.text(x, 0, info, fg(theme.dim))

        pills = [] of {String, RGB}
        pills << {" DEMO ", theme.special} if @state.demo
        pills << {" DAEMON ", theme.special} if @state.daemon
        pills << {" VIM ", theme.special} if @state.vim_mode
        pills << {" #{state_label} ", state_color}
        right = w - 1
        pills.reverse_each do |text, color|
          right -= text.size
          @canvas.text(right, 0, text, theme.pill(color))
          right -= 1
        end
      end

      # CurveFan's control-state tints: green = macOS, blue = curve, orange/red = attention.
      private def state_color : RGB
        case status.state
        when .curve?              then theme.accent
        when .auto?, .stopped?    then theme.ok
        when .monitor?, .no_fans? then theme.warn
        else                           theme.hot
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

      # The three cards side by side, in a row starting at `y`.
      private def draw_cards(y : Int32, w : Int32) : Nil
        third = w // 3
        card(0, y, third, "Fan") { draw_fan_card(0, y, third) }
        card(third, y, third, "Temperatures") { draw_temperature_card(third, y) }
        card(2 * third, y, w - 2 * third, control_title) { draw_control_card(2 * third, y) }
      end

      # A rounded card; whatever the block draws is clipped to its inside.
      private def card(x : Int32, y : Int32, w : Int32, title : String, &) : Nil
        @canvas.box(x, y, w, CARD_ROWS, fg(theme.border), title, fg(theme.dim, bold: true))
        @canvas.clip(x + 1, x + w - 2) { yield }
      end

      private def control_title : String
        "Control · delay #{delay_label}"
      end

      private def delay_label : String
        up, down = status.delay_up, status.delay_down
        up == down ? "#{up}s" : "↑#{up}s ↓#{down}s"
      end

      private def draw_fan_card(x : Int32, y : Int32, w : Int32) : Nil
        fans = status.fans
        if fans.empty?
          @canvas.text(x + 2, y + 1, "No fan detected", fg(theme.warn))
          @canvas.text(x + 2, y + 2, "nothing to control", fg(theme.dim))
          return
        end

        if fans.size == 1
          fan = fans.first
          after = @canvas.text(x + 2, y + 1, fan.actual.round.to_i.to_s, fg(theme.text, bold: true))
          @canvas.text(after + 1, y + 1, "RPM", fg(theme.dim))
          gauge(x + 2, y + 2, w - 4, fan)
          @canvas.text(x + 2, y + 3, "range #{fan.min.round.to_i}–#{fan.max.round.to_i}", fg(theme.dim))
          @canvas.text(x + 2, y + 4, "mode  #{fan.mode.to_s.downcase}", fg(theme.dim))
        else
          fans.first(4).each_with_index do |fan, i|
            label = "F#{fan.index} #{fan.actual.round.to_i.to_s.rjust(4)} "
            after = @canvas.text(x + 2, y + 1 + i, label, fg(theme.text, bold: true))
            gauge(after, y + 1 + i, x + w - 2 - after, fan)
          end
        end
      end

      private def gauge(x : Int32, y : Int32, w : Int32, fan : Fan) : Nil
        percent = " #{(fan.ratio * 100).round.to_i}%"
        bar = w - percent.size - 2
        return if bar < 3
        filled = (fan.ratio * bar).round.to_i
        @canvas.put(x, y, '▕', fg(theme.border))
        @canvas.hline(x + 1, y, filled, '█', fg(theme.accent))
        @canvas.hline(x + 1 + filled, y, bar - filled, '░', fg(theme.grid))
        @canvas.put(x + 1 + bar, y, '▏', fg(theme.border))
        @canvas.text(x + 2 + bar, y, percent, fg(theme.dim))
      end

      private def draw_temperature_card(x : Int32, y : Int32) : Nil
        temps = status.temperatures
        row(x, y + 1, "CPU", temps.cpu, temps.cpu_max.try { |max| "max #{max.round.to_i}°" })
        row(x, y + 2, "GPU", temps.gpu)
        row(x, y + 3, "Memory", temps.memory)
        row(x, y + 4, "Curve", status.effective_temperature, "smoothed")
      end

      private def row(x : Int32, y : Int32, label : String, value : Float64?, extra : String? = nil) : Nil
        @canvas.text(x + 2, y, label, fg(theme.dim))
        text = value ? "#{value.round(1)}°C" : "—"
        after = @canvas.text(x + 10, y, text.rjust(7), fg(theme.temperature(value), bold: true))
        @canvas.text(after + 2, y, extra, fg(theme.dim)) if extra
      end

      private def draw_control_card(x : Int32, y : Int32) : Nil
        label = fg(theme.dim)
        @canvas.text(x + 2, y + 1, "State", label)
        @canvas.text(x + 10, y + 1, state_description, fg(state_color, bold: true))

        @canvas.text(x + 2, y + 2, "Now", label)
        if now = now_label
          after = @canvas.text(x + 10, y + 2, now, fg(theme.text))
          pending_hint.try { |hint| @canvas.text(after + 2, y + 2, hint, fg(theme.dim)) }
        else
          @canvas.text(x + 10, y + 2, "—", label)
        end

        @canvas.text(x + 2, y + 3, "Target", label)
        @canvas.text(x + 10, y + 3, target_label, fg(theme.text))

        @canvas.text(x + 2, y + 4, "Editing", label)
        @canvas.text(x + 10, y + 4, editing_label, fg(theme.accent, bold: true))
      end

      private def now_label : String?
        status.active_column.try { |column| "#{Curve.label(column)} → #{Curve.level_label(status.level)}" }
      end

      private def target_label : String
        targets = status.targets.values
        targets.empty? ? "— (macOS)" : targets.map { |rpm| "#{rpm.round.to_i}" }.join(" / ") + " RPM"
      end

      private def editing_label : String
        selected = @state.selected
        "#{Curve.label(selected)} → #{Curve.level_label(@state.curve[selected])}"
      end

      # "Auto in 3s": the temperature already moved into another column,
      # whose level the curve applies once that side's delay has passed.
      private def pending_hint : String?
        column = status.pending_column
        wait = status.pending_in
        return unless column && wait
        next_level = status.curve[column]?
        return if next_level == status.level
        "#{Curve.level_label(next_level)} in #{wait.ceil.to_i}s"
      end

      private def state_description : String
        case status.state
        when .curve?      then "fantui curve"
        when .auto?       then "macOS automatic"
        when .monitor?    then "monitor only (sudo fantui install)"
        when .guard?      then "≥#{Controller::THERMAL_GUARD.to_i}°C, macOS"
        when .no_sensors? then "no temperature, macOS"
        when .no_fans?    then "fanless Mac"
        when .stopped?    then "stopped (fantui start)"
        else                   status.error || "SMC error, macOS"
        end
      end

      # The cards in one line: fan speed, temperatures, what the curve
      # does, the delay. Groups that do not fit are left out, last first.
      private def draw_summary(y : Int32, w : Int32) : Nil
        groups = [] of Array({String, Style})
        status.fans.first?.try do |fan|
          groups << [{"#{fan.actual.round.to_i} RPM", fg(theme.text, bold: true)},
                     {" #{(fan.ratio * 100).round.to_i}%", fg(theme.dim)}]
        end
        temps = status.temperatures
        readings = [] of {String, Style}
        { {"CPU", temps.cpu}, {"GPU", temps.gpu}, {"Curve", status.effective_temperature} }.each_with_index do |(label, value), i|
          readings << {"#{"  " unless i.zero?}#{label} ", fg(theme.dim)}
          readings << {value ? "#{value.round(1)}°C" : "—", fg(theme.temperature(value), bold: true)}
        end
        groups << readings
        now = [{now_label || state_description, fg(state_color, bold: true)}]
        pending_hint.try { |hint| now << {"  #{hint}", fg(theme.dim)} }
        groups << now
        groups << [{"delay #{delay_label}", fg(theme.dim)}]

        separator = "  │  "
        length = -> { groups.sum(&.sum(&.[0].size)) + separator.size * (groups.size - 1) }
        while groups.size > 1 && length.call > w - 2
          groups.pop
        end
        x = 1
        @canvas.clip(1, w - 2) do
          groups.each_with_index do |group, i|
            x = @canvas.text(x, y, separator, fg(theme.border)) unless i.zero?
            group.each { |text, style| x = @canvas.text(x, y, text, style) }
          end
        end
      end

      # Temperature and fan speed over time, newest on the right. The
      # temperature scales to what is on screen (at least a 10°C span);
      # the fan runs from its minimum to its maximum RPM.
      private def draw_history(x : Int32, y : Int32, w : Int32, rows : Int32) : Nil
        inner = rows - 2
        graph_w = w - 2 - 6 - 14
        samples = @state.history.to_a.last(Math.max(graph_w, 0))
        seconds = samples.size * App::HISTORY_STEP.total_seconds.to_i
        span = seconds < 120 ? "#{seconds}s" : "#{seconds // 60} min"
        @canvas.box(x, y, w, rows, fg(theme.border), "History · last #{span}", fg(theme.dim, bold: true))
        return if inner < 2 || graph_w < 8

        temp_rows = (inner + 1) // 2
        fan_rows = inner - temp_rows
        temp_y, fan_y = y + 1, y + 1 + temp_rows
        @canvas.text(x + 2, temp_y + temp_rows - 1, "Temp", fg(theme.dim))
        @canvas.text(x + 2, fan_y + fan_rows - 1, "Fan", fg(theme.dim))
        if samples.empty?
          @canvas.text(x + 8, temp_y + temp_rows - 1, "collecting…", fg(theme.dim))
          return
        end

        graph_x = x + 7 + graph_w - samples.size
        known = samples.compact_map(&.temperature)
        low, high = history_range(known)
        samples.each_with_index do |sample, i|
          sample.temperature.try do |value|
            bar(graph_x + i, temp_y, temp_rows, (value - low) / (high - low), theme.temperature(value))
          end
          sample.fan.try { |ratio| bar(graph_x + i, fan_y, fan_rows, ratio, theme.accent) }
        end

        label_x = x + 8 + graph_w
        unless known.empty?
          coolest, hottest = known.min.round.to_i, known.max.round.to_i
          range = coolest == hottest ? "#{coolest}°C" : "#{coolest}–#{hottest}°C"
          @canvas.text(label_x, temp_y + temp_rows - 1, range, fg(theme.dim))
        end
        status.fans.first?.try do |fan|
          @canvas.text(label_x, fan_y + fan_rows - 1, "#{fan.actual.round.to_i} RPM", fg(theme.dim))
        end
      end

      private def history_range(values : Array(Float64)) : {Float64, Float64}
        return {0.0, 1.0} if values.empty?
        low, high = values.min, values.max
        padding = Math.max(10.0 - (high - low), 0.0) / 2
        {low - padding, high + padding}
      end

      # One column of a bar graph, `rows` cells tall, filled from the bottom.
      private def bar(x : Int32, y : Int32, rows : Int32, value : Float64, color : RGB) : Nil
        eighths = (value.clamp(0.0, 1.0) * rows * 8).round.to_i.clamp(1, rows * 8)
        rows.times do |row|
          level = (eighths - row * 8).clamp(0, 8)
          @canvas.put(x, y + rows - 1 - row, BARS[level], fg(color)) if level > 0
        end
      end

      private def draw_footer(w : Int32, h : Int32) : Nil
        draw_message(w, h - 2)

        quit = @state.daemon ? "quit (curve keeps running)" : "quit"
        keys = if @state.vim_mode
                 [{"h/l", "temperature"}, {"k/j", "power"}, {"0/$", "first/last"}, {": /", "command"}, {"q", quit}]
               else
                 [{"←/→", "temperature"}, {"↑/↓", "power"}, {"/", "command"}, {"q", quit}]
               end
        x = 1
        keys.each do |key, action|
          x = @canvas.text(x, h - 1, key, fg(theme.accent, bold: true))
          x = @canvas.text(x + 1, h - 1, action, fg(theme.dim)) + 3
        end
      end

      # The command being typed, or the latest notice or error.
      private def draw_message(w : Int32, line : Int32) : Nil
        if command = @state.command
          x = @canvas.text(1, line, command, fg(theme.text, bold: true))
          @canvas.put(x, line, '█', fg(theme.accent))
          hint = command_hint(command[1..])
          @canvas.text(w - hint.size - 1, line, hint, fg(theme.dim)) if x + hint.size + 4 < w
        elsif notice = @state.notice
          @canvas.text(1, line, notice.text[0, Math.max(w - 2, 0)], fg(theme.tone(notice.tone), bold: true))
        elsif error = status.error
          @canvas.text(1, line, error[0, Math.max(w - 2, 0)], fg(theme.hot))
        end
      end

      # The commands that match what is typed; a single match shows its usage.
      private def command_hint(typed : String) : String
        name = typed.split(' ').first? || ""
        found = App::COMMANDS.select { |command, _, _| command.starts_with?(name.downcase) }
        exact = found.find { |command, _, _| command == name.downcase }
        found = [exact] if exact
        case found.size
        when 0 then "no such command · esc cancel"
        when 1
          command, arguments, about = found.first
          "/#{command}#{" " unless arguments.empty?}#{arguments} — #{about}"
        else
          "#{found.map(&.[0]).join(" · ")}    tab complete · enter run · esc cancel"
        end
      end

      private def draw_help(w : Int32, h : Int32) : Nil
        lines = [
          {"←/→   (vim: h/l)", "choose a temperature column"},
          {"↑/↓   (vim: k/j)", "fan power for it: Auto, 10% … 100%"},
          {"Home/End (vim: 0/$)", "first / last column"},
          {"/theme [name]", "color theme, with a live preview"},
          {"/layout [name]", "what is shown: full, curve, compact…"},
          {"/delay [up|down] [s]", "seconds a temperature must hold"},
          {"/vim", "toggle vim mode (saved)"},
          {"/reset", "restore the default curve"},
          {"/quit  or  q", "quit (fans go back to macOS)"},
          {"", ""},
          {"Auto", "macOS controls the fan for that column"},
          {"10–100%", "share of the fan's RPM range (min → max)"},
          {"Curve temp", "hotter of CPU/GPU average, smoothed"},
        ]
        box_w = Math.min(68, w - 4)
        box_h = Math.min(lines.size + 4, h)
        x = (w - box_w) // 2
        y = Math.max((h - box_h) // 2, 0)
        panel(x, y, box_w, box_h, "Help")
        lines.first(Math.max(box_h - 4, 0)).each_with_index do |(key, text), i|
          @canvas.text(x + 2, y + 2 + i, key, theme.overlay(theme.accent, bold: true))
          @canvas.text(x + 24, y + 2 + i, text[0, Math.max(box_w - 26, 0)], theme.overlay)
        end
      end

      # A filled box on top of the screen.
      private def panel(x : Int32, y : Int32, w : Int32, h : Int32, title : String) : Nil
        h.times { |row| @canvas.hline(x, y + row, w, ' ', theme.overlay) }
        @canvas.box(x, y, w, h, theme.overlay(theme.accent), title, theme.overlay(theme.accent, bold: true))
      end

      # ── pickers ─────────────────────────────────────────────────────────

      # The list on the left, an example of the highlighted item on the
      # right (when there is room); the screen behind previews it too.
      private def draw_picker(w : Int32, h : Int32, picker : Picker) : Nil
        box_w = Math.min(w - 4, 76)
        box_h = Math.min(h - 2, 18)
        return if box_w < 30 || box_h < 7
        x = (w - box_w) // 2
        y = (h - box_h) // 2
        panel(x, y, box_w, box_h, picker.title)

        example = box_w >= 64
        list_w = example ? 38 : box_w - 4
        draw_picker_filter(x + 2, y + 1, list_w, picker)
        draw_picker_list(x + 2, y + 2, list_w, box_h - 4, picker)
        draw_picker_keys(x + 2, y + box_h - 2, box_w - 4, picker)
        return unless example

        divider = x + 3 + list_w
        @canvas.vline(divider, y + 1, box_h - 3, '│', theme.overlay(theme.border))
        @canvas.clip(divider + 2, x + box_w - 3) do
          draw_example(divider + 2, y + 1, x + box_w - 4 - divider, box_h - 3, picker)
        end
      end

      private def draw_picker_filter(x : Int32, y : Int32, w : Int32, picker : Picker) : Nil
        after = @canvas.text(x, y, "› ", theme.overlay(theme.accent, bold: true))
        after = @canvas.text(after, y, picker.query[0, Math.max(w - 4, 0)], theme.overlay(theme.text, bold: true))
        if picker.filtering?
          @canvas.put(after, y, '█', theme.overlay(theme.accent))
          @canvas.text(after + 2, y, "type to filter", theme.overlay(theme.dim)) if picker.query.empty?
        elsif picker.query.empty?
          @canvas.text(after, y, "/ to filter", theme.overlay(theme.dim))
        end
      end

      private def draw_picker_list(x : Int32, y : Int32, w : Int32, rows : Int32, picker : Picker) : Nil
        items = picker.visible
        if items.empty?
          @canvas.text(x + 2, y, "no match", theme.overlay(theme.dim))
          return
        end
        top = (picker.index - rows // 2).clamp(0, Math.max(items.size - rows, 0))
        @canvas.clip(x, x + w - 1) do
          items[top, rows].each_with_index do |item, i|
            draw_picker_item(x, y + i, w, item, top + i == picker.index)
          end
        end
      end

      private def draw_picker_item(x : Int32, y : Int32, w : Int32, item : Picker::Item, chosen : Bool) : Nil
        background = chosen ? theme.selected : theme.panel
        @canvas.hline(x, y, w, ' ', Style.new(bg: background))
        @canvas.text(x, y, chosen ? "❯ " : "  ", Style.new(fg: theme.accent, bg: background, bold: true))
        label = Style.new(fg: chosen ? theme.text : theme.dim, bg: background, bold: chosen)
        after = @canvas.text(x + 2, y, item.label, label)
        room = w - 2 - item.label.size - 2 - (item.swatch.empty? ? 0 : item.swatch.size * 2 + 1)
        @canvas.text(after + 2, y, item.hint[0, Math.max(room, 0)], Style.new(fg: theme.dim, bg: background))
        item.swatch.each_with_index do |color, i|
          @canvas.text(x + w - (item.swatch.size - i) * 2, y, "██", Style.new(fg: color, bg: background))
        end
      end

      private def draw_picker_keys(x : Int32, y : Int32, w : Int32, picker : Picker) : Nil
        keys = @state.vim_mode ? "j/k move · / filter · enter apply · esc cancel" : "↑/↓ move · enter apply · esc cancel"
        @canvas.text(x, y, keys[0, Math.max(w, 0)], theme.overlay(theme.dim))
        count = picker.visible.empty? ? "0/#{picker.size}" : "#{picker.index + 1}/#{picker.visible.size}"
        @canvas.text(x + w - count.size, y, count, theme.overlay(theme.dim)) if keys.size + count.size + 2 <= w
      end

      private def draw_example(x : Int32, y : Int32, w : Int32, h : Int32, picker : Picker) : Nil
        case picker.kind
        in .theme?  then draw_theme_example(x, y, w)
        in .layout? then draw_layout_example(x, y, w)
        in .delay?  then draw_delay_example(x, y, w, picker)
        end
      end

      # The highlighted theme's own colors on a tiny piece of the editor.
      private def draw_theme_example(x : Int32, y : Int32, w : Int32) : Nil
        @canvas.text(x, y, theme.name, theme.overlay(theme.text, bold: true))
        @canvas.text(x, y + 1, "/theme #{theme.id}", theme.overlay(theme.dim))

        after = @canvas.text(x, y + 3, " fantui ", theme.pill(theme.accent))
        after = @canvas.text(after + 1, y + 3, " AUTO ", theme.pill(theme.ok))
        after = @canvas.text(after + 1, y + 3, " WARN ", theme.pill(theme.warn))
        @canvas.text(after + 1, y + 3, " HOT ", theme.pill(theme.hot))

        after = @canvas.text(x, y + 5, "41.5°C", theme.overlay(theme.ok, bold: true))
        after = @canvas.text(after + 2, y + 5, "63.0°C", theme.overlay(theme.warn, bold: true))
        after = @canvas.text(after + 2, y + 5, "88.2°C", theme.overlay(theme.hot, bold: true))
        @canvas.text(after + 2, y + 5, "VIM", theme.overlay(theme.special, bold: true))

        base = theme.bg || theme.panel
        curve = ["┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━━━━━●", "┈┈┈┈┈┈┈┈┏━━━━━━━◉┈┈┈┈┈┈┈┈", "━━━━━━━○┛┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈"]
        curve.each_with_index do |line, row|
          line.each_char_with_index do |char, column|
            tint = (8..16).includes?(column) ? theme.selected : (column > 16 || (column > 8 && row > 0) ? theme.area : base)
            color = char == '┈' ? theme.grid : (char == '◉' ? theme.text : theme.accent)
            @canvas.put(x + column, y + 7 + row, char, Style.new(fg: color, bg: tint, bold: char != '┈'))
          end
        end
        @canvas.text(x, y + 10, "───────┬────────┬───────┬", Style.new(fg: theme.border, bg: base))
        @canvas.text(x + 5, y + 11, "40°C", theme.overlay(theme.dim))
        @canvas.text(x + 14, y + 11, " 50°C ", theme.pill(theme.accent))
        @canvas.text(x + 22, y + 11, "60°C", theme.overlay(theme.dim))
        @canvas.text(x, y + 13, "#{@state.picker.try(&.size)} themes · wavellite catalog"[0, w], theme.overlay(theme.dim))
      end

      private def draw_layout_example(x : Int32, y : Int32, w : Int32) : Nil
        @canvas.text(x, y, layout.id, theme.overlay(theme.text, bold: true))
        row = y + 1
        wrap(layout.description, w).each do |line|
          @canvas.text(x, row, line, theme.overlay(theme.dim))
          row += 1
        end
        layout.sketch.each_with_index do |line, i|
          line.each_char_with_index do |char, column|
            color = char.in?('━', '┏', '┛', '┃') || BARS.includes?(char) && char != ' ' ? theme.accent : (char.letter? || char == '·' ? theme.dim : theme.border)
            @canvas.put(x + column, row + 1 + i, char, theme.overlay(color))
          end
        end
        need_w, need_h = Screen.min_size(layout)
        fits = @canvas.width >= need_w && @canvas.height >= need_h
        @canvas.text(x, row + 2 + layout.sketch.size, "needs #{need_w}×#{need_h}#{" — too small now" unless fits}",
          theme.overlay(fits ? theme.dim : theme.warn))
      end

      private def draw_delay_example(x : Int32, y : Int32, w : Int32, picker : Picker) : Nil
        seconds = picker.current.try(&.value.to_i?)
        up = picker.scope == "down" ? status.delay_up : seconds
        down = picker.scope == "up" ? status.delay_down : seconds
        @canvas.text(x, y, "Delay before following", theme.overlay(theme.text, bold: true))
        row = y + 2
        text = "The temperature must stay in a new range this long before the fan changes to that range's level."
        wrap(text, w).each do |line|
          @canvas.text(x, row, line, theme.overlay(theme.dim))
          row += 1
        end
        { {"heating ↑", up, picker.scope != "down"}, {"cooling ↓", down, picker.scope != "up"} }.each_with_index do |(label, value, changing), i|
          @canvas.text(x, row + 1 + i, label, theme.overlay(theme.dim))
          shown = value ? (value.zero? ? "at once" : "#{value} s") : "—"
          @canvas.text(x + 11, row + 1 + i, shown, theme.overlay(changing ? theme.accent : theme.text, bold: changing))
        end
        @canvas.text(x, row + 4, "/delay up N · /delay down N", theme.overlay(theme.dim))
        @canvas.text(x, row + 5, "any value from 0 to #{Controller::MAX_DELAY} can be typed"[0, w], theme.overlay(theme.dim))
      end

      private def wrap(text : String, width : Int32) : Array(String)
        lines = [""]
        text.split(' ').each do |word|
          if lines.last.empty?
            lines[-1] = word
          elsif lines.last.size + 1 + word.size <= width
            lines[-1] += " #{word}"
          else
            lines << word
          end
        end
        lines
      end
    end
  end
end
