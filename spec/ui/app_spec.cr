require "../spec_helper"

alias KC = Fangui::TUI::KeyCode

private def with_app(temperature = 45.0, &)
  SpecHelpers.with_config_path do |path|
    config = Fangui::Config.load(path)
    curve = Fangui::Curve.new(config.curve)
    _, hardware = SpecHelpers.hardware(temperature: temperature)
    controller = Fangui::Controller.new(hardware, curve, true)
    controller.tick
    session = Fangui::UI::LocalSession.new(controller, hardware)
    yield Fangui::UI::App.new(config, curve, session, "Apple M4"), path
  end
end

private def picker(app) : Fangui::UI::Picker
  app.picker || raise "no picker is open"
end

private def type(app, text : String)
  Fangui::TUI::Keys.parse(text).each { |key| app.handle(key) }
end

describe Fangui::UI::App do
  it "starts on the column of the current temperature" do
    with_app(temperature: 45.0) { |app| app.selected.should eq(2) }
  end

  it "moves between temperatures with ←/→ and changes power with ↑/↓" do
    with_app do |app, path|
      app.handle(SpecHelpers.key(KC::Left))
      app.selected.should eq(1)
      app.handle(SpecHelpers.key(KC::Up))
      app.handle(SpecHelpers.key(KC::Up))
      app.curve[1].should eq(20)
      app.handle(SpecHelpers.key(KC::Down))
      app.curve[1].should eq(10)
      Fangui::Config.load(path).curve[1].should eq(10) # saved right away
    end
  end

  it "stops at the ends of the scale" do
    with_app do |app|
      12.times { app.handle(SpecHelpers.key(KC::Left)) }
      app.selected.should eq(0)
      12.times { app.handle(SpecHelpers.key(KC::Right)) }
      app.selected.should eq(Fangui::Curve::COLUMNS - 1)
      15.times { app.handle(SpecHelpers.key(KC::Up)) }
      app.curve[Fangui::Curve::COLUMNS - 1].should eq(100)
    end
  end

  it "ignores h/j/k/l until vim mode is on" do
    with_app do |app|
      before = app.selected
      type(app, "hl")
      app.selected.should eq(before)
      app.quit?.should be_false
    end
  end

  it "toggles vim mode with /vim, says so and remembers it" do
    with_app do |app, path|
      type(app, "/vim\r")
      app.vim_mode?.should be_true
      app.notice.try(&.text).should eq("vim mode (activated)")
      Fangui::Config.load(path).vim_mode?.should be_true

      type(app, "/vim\r")
      app.vim_mode?.should be_false
      app.notice.try(&.text).should eq("vim mode (deactivated)")
      Fangui::Config.load(path).vim_mode?.should be_false
    end
  end

  it "uses h/l for temperature and k/j for power in vim mode" do
    with_app do |app|
      type(app, "/vim\r")
      start = app.selected
      type(app, "h")
      app.selected.should eq(start - 1)
      type(app, "l")
      app.selected.should eq(start)
      type(app, "kk")
      app.curve[start].should eq(20)
      type(app, "j")
      app.curve[start].should eq(10)
      type(app, "$")
      app.selected.should eq(Fangui::Curve::COLUMNS - 1)
      type(app, "0")
      app.selected.should eq(0)
    end
  end

  it "opens the command line with : in vim mode" do
    with_app do |app|
      type(app, ":")
      app.command.should be_nil
      type(app, "/vim\r:")
      app.command.should eq(":")
      type(app, "q\r")
      app.quit?.should be_true
    end
  end

  it "edits and cancels the command line" do
    with_app do |app|
      type(app, "/vx\u007fim")
      app.command.should eq("/vim")
      app.handle(SpecHelpers.key(KC::Escape))
      app.command.should be_nil
      app.vim_mode?.should be_false
    end
  end

  it "reports unknown commands" do
    with_app do |app|
      type(app, "/fly\r")
      app.notice.try(&.text).to_s.should contain("unknown command: /fly")
    end
  end

  it "resets the curve and shows help" do
    with_app do |app|
      app.handle(SpecHelpers.key(KC::Up))
      type(app, "/reset\r")
      app.curve.levels.should eq(Fangui::Curve::DEFAULT)
      type(app, "/help\r")
      app.help?.should be_true
      type(app, "x")
      app.help?.should be_false
    end
  end

  it "quits with q, Ctrl+C or /quit" do
    with_app { |app| type(app, "q"); app.quit?.should be_true }
    with_app { |app| app.handle(SpecHelpers.key(KC::CtrlC)); app.quit?.should be_true }
    with_app { |app| type(app, "/quit\r"); app.quit?.should be_true }
  end

  it "lets notices expire" do
    with_app do |app|
      type(app, "/vim\r")
      app.expire_notice(Time.instant).should be_false
      app.expire_notice(Time.instant + 5.seconds).should be_true
      app.notice.should be_nil
    end
  end

  describe "/theme" do
    it "opens a picker that previews while moving and saves on enter" do
      with_app do |app, path|
        type(app, "/theme\r")
        picker = picker(app)
        picker.size.should eq(Fangui::TUI::Themes.all.size)
        app.theme.id.should eq("fangui")

        app.handle(SpecHelpers.key(KC::Down))
        app.theme.id.should eq("warm_paper") # previewed
        app.config.theme.should eq("fangui") # not saved yet

        type(app, "monok")
        app.theme.id.should eq("monokai")
        app.handle(SpecHelpers.key(KC::Enter))
        app.picker.should be_nil
        app.theme.id.should eq("monokai")
        app.notice.try(&.text).should eq("theme: Monokai")
        Fangui::Config.load(path).theme.should eq("monokai")
      end
    end

    it "puts the saved theme back on esc" do
      with_app do |app|
        type(app, "/theme\r")
        3.times { app.handle(SpecHelpers.key(KC::Down)) }
        app.theme.id.should_not eq("fangui")
        app.handle(SpecHelpers.key(KC::Escape))
        app.picker.should be_nil
        app.theme.id.should eq("fangui")
      end
    end

    it "applies a theme named on the command line, or lists the ones that match" do
      with_app do |app|
        type(app, "/theme solarized dark\r")
        app.picker.should be_nil
        app.theme.id.should eq("solarized_dark")

        type(app, "/theme solarized\r")
        picker(app).visible.map(&.value).should eq(["solarized_dark", "solarized_light"])
        app.handle(SpecHelpers.key(KC::Escape)) # clears the filter
        app.handle(SpecHelpers.key(KC::Escape))
        app.theme.id.should eq("solarized_dark")

        type(app, "/theme nothing-like-this\r")
        app.picker.should be_nil
        app.notice.try(&.text).to_s.should contain("no theme matches")
      end
    end

    it "starts with the saved theme and falls back to the classic one" do
      with_app do |app, path|
        app.config.theme = "tokyo_midnight"
        app.config.save
        config = Fangui::Config.load(path)
        Fangui::UI::App.new(config, app.curve, app.session, "Apple M4").theme.name.should eq("Tokyo Midnight")
        config.theme = "gone"
        Fangui::UI::App.new(config, app.curve, app.session, "Apple M4").theme.id.should eq("fangui")
      end
    end
  end

  describe "/layout" do
    it "previews layouts in a picker and remembers the chosen one" do
      with_app do |app, path|
        type(app, "/layout\r")
        picker(app).size.should eq(Fangui::UI::Layout.values.size)
        app.handle(SpecHelpers.key(KC::Down))
        app.layout.should eq(Fangui::UI::Layout::Full)
        app.handle(SpecHelpers.key(KC::Up))
        app.handle(SpecHelpers.key(KC::Up)) # wraps around
        app.layout.should eq(Fangui::UI::Layout::Zen)
        app.handle(SpecHelpers.key(KC::Enter))
        Fangui::Config.load(path).layout.should eq("zen")

        type(app, "/layout curve\r")
        app.layout.should eq(Fangui::UI::Layout::Curve)
        type(app, "/layout\r")
        app.handle(SpecHelpers.key(KC::Down))
        app.handle(SpecHelpers.key(KC::CtrlC))
        app.layout.should eq(Fangui::UI::Layout::Curve)
      end
    end
  end

  describe "/delay" do
    it "sets both delays, or one side, and remembers them" do
      with_app do |app, path|
        type(app, "/delay 10\r")
        app.session.status.delay_up.should eq(10)
        app.session.status.delay_down.should eq(10)
        app.notice.try(&.text).should eq("delay: 10s")

        type(app, "/delay up 3\r")
        type(app, "/buffer down 20s\r")
        app.session.status.delay_up.should eq(3)
        app.session.status.delay_down.should eq(20)
        app.notice.try(&.text).should eq("delay: heating 3s · cooling 20s")
        loaded = Fangui::Config.load(path)
        loaded.delay_up.should eq(3)
        loaded.delay_down.should eq(20)
      end
    end

    it "refuses what is not 0–120 seconds" do
      with_app do |app|
        type(app, "/delay 500\r")
        app.notice.try(&.text).to_s.should contain("0–120 seconds")
        type(app, "/delay soon\r")
        app.session.status.delay_down.should eq(5)
      end
    end

    it "offers presets in a picker and takes any typed number" do
      with_app do |app|
        type(app, "/delay\r")
        picker = picker(app)
        picker.current.try(&.value).should eq("5") # the current cooling delay
        type(app, "12")
        picker.current.try(&.label).should eq("12 s")
        app.handle(SpecHelpers.key(KC::Enter))
        app.session.status.delay_up.should eq(12)
        app.session.status.delay_down.should eq(12)

        type(app, "/delay up\r")
        picker(app).title.should eq("Delay · heating up")
        app.handle(SpecHelpers.key(KC::Home))
        app.handle(SpecHelpers.key(KC::Enter))
        app.session.status.delay_up.should eq(0)
        app.session.status.delay_down.should eq(12)
      end
    end
  end

  it "moves with j/k and filters after / in a picker in vim mode" do
    with_app do |app|
      type(app, "/vim\r/layout\r")
      type(app, "jj")
      app.layout.should eq(Fangui::UI::Layout::Curve)
      type(app, "k")
      app.layout.should eq(Fangui::UI::Layout::Full)
      type(app, "/sta")
      app.layout.should eq(Fangui::UI::Layout::Stats)
      app.handle(SpecHelpers.key(KC::Escape)) # back to the whole list
      picker(app).query.should eq("")
      type(app, "q")
      app.picker.should be_nil
      app.layout.should eq(Fangui::UI::Layout::Default)
    end
  end

  it "completes a command with tab" do
    with_app do |app|
      type(app, "/th\t")
      app.command.should eq("/theme ")
      type(app, "\e/re\t")
      app.command.should eq("/reset")
      type(app, "\e/\t")
      app.command.should eq("/") # several commands match
    end
  end

  it "samples the history at most once per step, up to its size" do
    with_app do |app|
      start = Time.instant
      app.record_sample(start).should be_true
      app.record_sample(start + 1.second).should be_false
      app.record_sample(start + 2.seconds).should be_true
      app.history.size.should eq(2)
      app.history.last.temperature.should eq(app.session.status.effective_temperature)
      (Fangui::UI::App::HISTORY_SIZE + 5).times { |i| app.record_sample(start + (10 + i * 2).seconds) }
      app.history.size.should eq(Fangui::UI::App::HISTORY_SIZE)
    end
  end

  it "draws the pickers with an example of the highlighted item" do
    with_app do |app|
      draw = -> do
        canvas = Fangui::TUI::Canvas.new(110, 30, app.theme.base)
        Fangui::UI::Screen.new(canvas, app.state).draw
        canvas.to_lines.join('\n')
      end
      type(app, "/theme mono\r")
      text = draw.call
      text.should contain("─ Theme ─")
      text.should contain("❯ Monochrome")
      text.should contain("/theme monochrome")
      text.should contain("1/2")
      app.handle(SpecHelpers.key(KC::CtrlC))

      type(app, "/layout\r")
      text = draw.call
      text.should contain("❯ default")
      text.should contain("needs 72×24")
      app.handle(SpecHelpers.key(KC::CtrlC))

      type(app, "/delay down\r")
      text = draw.call
      text.should contain("Delay · cooling down")
      text.should contain("cooling ↓  5 s")
      text.should contain("heating ↑  at once")
      app.handle(SpecHelpers.key(KC::CtrlC))

      type(app, "/de")
      draw.call.should contain("/delay [up|down] [seconds]")
    end
  end
end
