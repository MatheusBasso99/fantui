module FanGui
  module UI
    # Keyboard handling and UI state, kept free of terminal I/O so the
    # specs can drive it key by key.
    class App
      include TUI

      NOTICE_TIME = 4.seconds
      # In vim mode: h/l move between temperatures, k/j change the fan power.
      VIM_KEYS = {
        'h' => KeyCode::Left, 'l' => KeyCode::Right,
        'k' => KeyCode::Up, 'j' => KeyCode::Down,
        '0' => KeyCode::Home, '^' => KeyCode::Home, '$' => KeyCode::End,
      }

      getter curve : Curve
      getter config : Config
      getter session : Session
      getter selected : Int32
      getter command : String?
      getter notice : Notice?
      getter? help = false
      getter? quit = false

      def initialize(@config : Config, @curve : Curve, @session : Session,
                     @chip : String, @demo : Bool = false)
        @selected = @session.status.active_column || 0
        @config.warning.try { |warning| notify(warning, Theme::ORANGE) }
        @session.notice.try { |notice| notify(notice, Theme::ORANGE) }
      end

      def vim_mode? : Bool
        @config.vim_mode?
      end

      def state : ScreenState
        ScreenState.new(chip: @chip, demo: @demo, vim_mode: vim_mode?, curve: @curve,
          selected: @selected, status: @session.status, daemon: @session.daemon?,
          command: @command, notice: @notice, help: help?)
      end

      # Drops the notice once it has been on screen long enough. Returns true if it did.
      def expire_notice(now : Time::Instant = Time.instant) : Bool
        return false unless (notice = @notice) && now >= notice.expires_at
        @notice = nil
        true
      end

      def request_quit : Nil
        @quit = true
      end

      def handle(key : Key) : Nil
        if @command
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
        when .char?
          @command = text + key.char.to_s if text.size < 40
        end
      end

      def run_command(input : String) : Nil
        case name = input.strip.downcase
        when ""
          # nothing typed
        when "vim"
          @config.vim_mode = !vim_mode?
          save
          notify("vim mode (#{vim_mode? ? "activated" : "deactivated"})", Theme::PURPLE)
        when "reset"
          @curve.reset
          curve_changed
          notify("curve reset to the default", Theme::GREEN)
        when "help", "h", "?"
          @help = true
        when "q", "q!", "quit", "exit", "wq", "x"
          @quit = true
        else
          notify("unknown command: /#{name}   (try /help)", Theme::RED)
        end
      end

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
        @session.curve_changed(@curve.levels.dup).try { |error| notify(error, Theme::RED) }
      end

      private def save : Nil
        @config.save
      rescue ex : File::Error
        notify("could not save #{@config.path}: #{ex.message}", Theme::RED)
      end

      private def notify(text : String, color : RGB) : Nil
        @notice = Notice.new(text, color, Time.instant + NOTICE_TIME)
      end
    end
  end
end
