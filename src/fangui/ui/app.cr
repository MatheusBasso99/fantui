module Fangui
  module UI
    # Keyboard handling and UI state, kept free of terminal I/O so the
    # specs can drive it key by key.
    class App
      include TUI

      NOTICE_TIME = 4.seconds
      # One history sample every HISTORY_STEP, HISTORY_SIZE of them kept.
      HISTORY_STEP = 2.seconds
      HISTORY_SIZE = 512
      PAGE         =   8
      # Seconds offered by `/delay`; any other value can be typed.
      DELAY_PRESETS = [0, 1, 2, 3, 5, 8, 10, 15, 20, 30, 45, 60]
      # In vim mode: h/l move between temperatures, k/j change the fan power.
      VIM_KEYS = {
        'h' => KeyCode::Left, 'l' => KeyCode::Right,
        'k' => KeyCode::Up, 'j' => KeyCode::Down,
        '0' => KeyCode::Home, '^' => KeyCode::Home, '$' => KeyCode::End,
      }
      # name, arguments, what it does — shown while a command is typed.
      COMMANDS = [
        {"theme", "[name]", "color theme, with a live preview"},
        {"layout", "[name]", "what the editor shows"},
        {"delay", "[up|down] [seconds]", "how long a temperature must hold before the fan follows"},
        {"vim", "", "toggle vim keys"},
        {"reset", "", "restore the default curve"},
        {"help", "", "keys and commands"},
        {"quit", "", "close the editor"},
      ]
      ALIASES = {
        "themes" => "theme", "layouts" => "layout", "buffer" => "delay",
        "h" => "help", "?" => "help",
        "q" => "quit", "q!" => "quit", "exit" => "quit", "wq" => "quit", "x" => "quit",
      }

      getter curve : Curve
      getter config : Config
      getter session : Session
      getter selected : Int32
      getter command : String?
      getter notice : Notice?
      getter picker : Picker?
      # What is on screen now: the saved choice, or the one a picker previews.
      getter theme : Palette
      getter layout : Layout
      getter history = Deque(Sample).new
      getter? help = false
      getter? quit = false

      @last_sample : Time::Instant?

      def initialize(@config : Config, @curve : Curve, @session : Session,
                     @chip : String, @demo : Bool = false)
        @selected = @session.status.active_column || 0
        @theme = saved_theme
        @layout = saved_layout
        @config.warning.try { |warning| notify(warning, Tone::Warn) }
        @session.notice.try { |notice| notify(notice, Tone::Warn) }
      end

      def vim_mode? : Bool
        @config.vim_mode?
      end

      def state : ScreenState
        ScreenState.new(chip: @chip, demo: @demo, vim_mode: vim_mode?, curve: @curve,
          selected: @selected, status: @session.status, daemon: @session.daemon?,
          command: @command, notice: @notice, help: help?, theme: @theme, layout: @layout,
          picker: @picker, history: @history)
      end

      # Drops the notice once it has been on screen long enough. Returns true if it did.
      def expire_notice(now : Time::Instant = Time.instant) : Bool
        return false unless (notice = @notice) && now >= notice.expires_at
        @notice = nil
        true
      end

      # Adds the current temperature and fan speed to the history, at most
      # once per HISTORY_STEP. Returns true if it did.
      def record_sample(now : Time::Instant = Time.instant) : Bool
        if last = @last_sample
          return false if now - last < HISTORY_STEP
        end
        @last_sample = now
        status = @session.status
        fans = status.fans
        fan = fans.empty? ? nil : fans.sum(&.ratio) / fans.size
        @history << Sample.new(status.effective_temperature, fan)
        @history.shift if @history.size > HISTORY_SIZE
        true
      end

      def request_quit : Nil
        @quit = true
      end

      def handle(key : Key) : Nil
        if picker = @picker
          picker_key(picker, key)
        elsif @command
          command_key(key)
        elsif help?
          @help = false
        else
          normal_key(key)
        end
      end

      private def normal_key(key : Key) : Nil
        key = vim_translate(key)
        case key.code
        when .left?             then select_column(@selected - 1)
        when .right?            then select_column(@selected + 1)
        when .up?               then change_level(up: true)
        when .down?             then change_level(up: false)
        when .home?             then select_column(0)
        when .end?              then select_column(Curve::COLUMNS - 1)
        when .ctrl_c?, .ctrl_d? then @quit = true
        when .escape?           then @notice = nil
        when .char?             then key.char.try { |char| char_key(char) }
        end
      end

      private def vim_translate(key : Key) : Key
        return key unless vim_mode? && (char = key.char) && (code = VIM_KEYS[char]?)
        Key.new(code)
      end

      private def char_key(char : Char) : Nil
        case char
        when 'q' then @quit = true
        when '/' then @command = "/"
        when ':' then @command = ":" if vim_mode?
        when '?' then @help = true
        end
      end

      private def command_key(key : Key) : Nil
        text = @command || return
        case key.code
        when .enter?
          @command = nil
          run_command(text[1..])
        when .escape?, .ctrl_c?
          @command = nil
        when .backspace?
          @command = text.size > 1 ? text[0...-1] : nil
        when .tab?
          @command = complete(text)
        when .char?
          @command = text + key.char.to_s if text.size < 40
        end
      end

      # Finishes the command name being typed when only one command starts with it.
      private def complete(text : String) : String
        typed = text[1..]
        return text if typed.includes?(' ')
        found = COMMANDS.select { |name, _, _| name.starts_with?(typed.downcase) }
        return text unless found.size == 1
        name, arguments, _ = found.first
        "#{text[0]}#{name}#{" " unless arguments.empty?}"
      end

      def run_command(input : String) : Nil
        words = input.strip.split
        return if words.empty?
        name = words.first.downcase
        arguments = words[1..]
        case ALIASES[name]? || name
        when "theme"  then theme_command(arguments.join(" "))
        when "layout" then layout_command(arguments.join(" "))
        when "delay"  then delay_command(arguments)
        when "vim"
          @config.vim_mode = !vim_mode?
          save
          notify("vim mode (#{vim_mode? ? "activated" : "deactivated"})", Tone::Special)
        when "reset"
          @curve.reset
          curve_changed
          notify("curve reset to the default", Tone::Ok)
        when "help" then @help = true
        when "quit" then @quit = true
        else
          notify("unknown command: /#{name}   (try /help)", Tone::Error)
        end
      end

      # ── /theme ────────────────────────────────────────────────────────

      private def theme_command(query : String) : Nil
        return open(theme_picker) if query.empty?
        if theme = Themes.find(query)
          return apply_theme(theme)
        end
        open(theme_picker, query) { notify("no theme matches '#{query}'   (/theme lists them)", Tone::Error) }
      end

      private def theme_picker : Picker
        items = Themes.all.map do |theme|
          hint = theme.id == Theme::DEFAULT.id ? "classic" : ""
          Picker::Item.new(theme.id, theme.name, hint, [theme.accent, theme.ok, theme.warn, theme.hot])
        end
        Picker.new(Picker::Kind::Theme, "Theme", items, @config.theme, filtering: !vim_mode?)
      end

      private def apply_theme(theme : Palette) : Nil
        @theme = theme
        @config.theme = theme.id
        save
        notify("theme: #{theme.name}", Tone::Ok)
      end

      private def saved_theme : Palette
        Themes.all.find { |theme| theme.id == @config.theme } || Theme::DEFAULT
      end

      # ── /layout ───────────────────────────────────────────────────────

      private def layout_command(query : String) : Nil
        return open(layout_picker) if query.empty?
        if layout = Layout.find(query)
          return apply_layout(layout)
        end
        open(layout_picker, query) { notify("no layout matches '#{query}'   (/layout lists them)", Tone::Error) }
      end

      private def layout_picker : Picker
        items = Layout.values.map { |layout| Picker::Item.new(layout.id, layout.id, layout.description) }
        Picker.new(Picker::Kind::Layout, "Layout", items, saved_layout.id, filtering: !vim_mode?)
      end

      private def apply_layout(layout : Layout) : Nil
        @layout = layout
        @config.layout = layout.id
        save
        notify("layout: #{layout.id}", Tone::Ok)
      end

      private def saved_layout : Layout
        Layout.find(@config.layout) || Layout::Default
      end

      # ── /delay ────────────────────────────────────────────────────────

      private def delay_command(arguments : Array(String)) : Nil
        scope = "both"
        if arguments.first?.try(&.downcase).in?("up", "down")
          scope = arguments.first.downcase
          arguments = arguments[1..]
        end
        return open(delay_picker(scope)) unless value = arguments.first?

        seconds = value.downcase.rchop('s').to_i?
        if arguments.size == 1 && seconds && Controller.valid_delay?(seconds)
          apply_delay(scope, seconds)
        else
          notify("delay: 0–#{Controller::MAX_DELAY} seconds, e.g. /delay 10 or /delay up 3", Tone::Error)
        end
      end

      private def delay_picker(scope : String) : Picker
        items = DELAY_PRESETS.map do |seconds|
          Picker::Item.new(seconds.to_s, "#{seconds} s", seconds.zero? ? "react at once" : "")
        end
        title = case scope
                when "up"   then "Delay · heating up"
                when "down" then "Delay · cooling down"
                else             "Delay"
                end
        current = scope == "up" ? @config.delay_up : @config.delay_down
        Picker.new(Picker::Kind::Delay, title, items, current.to_s, filtering: !vim_mode?, scope: scope)
      end

      # The session (the daemon, when there is one) takes the delay first:
      # nothing is saved if it refuses.
      private def apply_delay(scope : String, seconds : Int32) : Nil
        up = scope == "down" ? @config.delay_up : seconds
        down = scope == "up" ? @config.delay_down : seconds
        if error = @session.delay_changed(up, down)
          return notify(error, Tone::Error)
        end
        @config.delay_up = up
        @config.delay_down = down
        save
        notify("delay: #{App.delay_label(up, down)}", Tone::Ok)
      end

      def self.delay_label(up : Int32, down : Int32) : String
        up == down ? "#{up}s" : "heating #{up}s · cooling #{down}s"
      end

      # ── pickers ───────────────────────────────────────────────────────

      # Opens a picker, filtered by `query` if given; with no match the
      # block runs instead.
      private def open(picker : Picker, query : String = "", &) : Nil
        picker.query = query unless query.empty?
        return yield if picker.visible.empty?
        @picker = picker
        preview(picker)
      end

      private def open(picker : Picker) : Nil
        open(picker) { }
      end

      private def picker_key(picker : Picker, key : Key) : Nil
        case key.code
        when .enter?  then return confirm(picker)
        when .ctrl_c? then return cancel
        when .escape?
          return cancel if picker.query.empty?
          picker.query = ""
          picker.filtering = !vim_mode?
        when .backspace? then picker.erase
        when .char?      then key.char.try { |char| return cancel unless picker_char(picker, char) }
        else                  picker_move(picker, key.code)
        end
        preview(picker)
      end

      private def picker_move(picker : Picker, code : KeyCode) : Nil
        case code
        when .up?          then picker.move(-1)
        when .down?, .tab? then picker.move(+1)
        when .page_up?     then picker.jump(-PAGE)
        when .page_down?   then picker.jump(+PAGE)
        when .home?        then picker.jump(-picker.size)
        when .end?         then picker.jump(+picker.size)
        end
      end

      # Returns false when the key closes the picker.
      private def picker_char(picker : Picker, char : Char) : Bool
        if picker.filtering?
          picker.type(char)
          return true
        end
        case char
        when 'j' then picker.move(+1)
        when 'k' then picker.move(-1)
        when 'g' then picker.jump(-picker.size)
        when 'G' then picker.jump(+picker.size)
        when '/' then picker.filtering = true
        when 'q' then return false
        end
        true
      end

      # Shows the highlighted theme or layout right away, without saving it.
      private def preview(picker : Picker) : Nil
        value = picker.current.try(&.value)
        case picker.kind
        in .theme?  then @theme = Themes.all.find { |theme| theme.id == value } || saved_theme
        in .layout? then @layout = value.try { |name| Layout.find(name) } || saved_layout
        in .delay?  then nil
        end
      end

      private def confirm(picker : Picker) : Nil
        return cancel unless item = picker.current
        @picker = nil
        case picker.kind
        in .theme?  then apply_theme(@theme)
        in .layout? then apply_layout(@layout)
        in .delay?  then apply_delay(picker.scope, item.value.to_i)
        end
      end

      private def cancel : Nil
        @picker = nil
        @theme = saved_theme
        @layout = saved_layout
      end

      # ── curve ─────────────────────────────────────────────────────────

      private def select_column(column : Int32) : Nil
        @selected = column.clamp(0, Curve::COLUMNS - 1)
      end

      private def change_level(up : Bool) : Nil
        changed = up ? @curve.raise_level(@selected) : @curve.lower_level(@selected)
        curve_changed if changed
      end

      private def curve_changed : Nil
        @config.curve = @curve.levels.dup
        save
        @session.curve_changed(@curve.levels.dup).try { |error| notify(error, Tone::Error) }
      end

      private def save : Nil
        @config.save
      rescue ex : File::Error
        notify("could not save #{@config.path}: #{ex.message}", Tone::Error)
      end

      private def notify(text : String, tone : Tone) : Nil
        @notice = Notice.new(text, tone, Time.instant + NOTICE_TIME)
      end
    end
  end
end
