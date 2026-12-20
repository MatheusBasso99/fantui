require "../spec_helper"

alias KC = FanGui::TUI::KeyCode

private def with_app(temperature = 45.0, &)
  SpecHelpers.with_config_path do |path|
    config = FanGui::Config.load(path)
    curve = FanGui::Curve.new(config.curve)
    _, hardware = SpecHelpers.hardware(temperature: temperature)
    controller = FanGui::Controller.new(hardware, curve, true)
    controller.tick
    session = FanGui::UI::LocalSession.new(controller, hardware)
    yield FanGui::UI::App.new(config, curve, session, "Apple M4"), path
  end
end

private def type(app, text : String)
  FanGui::TUI::Keys.parse(text).each { |key| app.handle(key) }
end

describe FanGui::UI::App do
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
      FanGui::Config.load(path).curve[1].should eq(10) # saved right away
    end
  end

  it "stops at the ends of the scale" do
    with_app do |app|
      12.times { app.handle(SpecHelpers.key(KC::Left)) }
      app.selected.should eq(0)
      12.times { app.handle(SpecHelpers.key(KC::Right)) }
      app.selected.should eq(FanGui::Curve::COLUMNS - 1)
      15.times { app.handle(SpecHelpers.key(KC::Up)) }
      app.curve[FanGui::Curve::COLUMNS - 1].should eq(100)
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
      FanGui::Config.load(path).vim_mode?.should be_true

      type(app, "/vim\r")
      app.vim_mode?.should be_false
      app.notice.try(&.text).should eq("vim mode (deactivated)")
      FanGui::Config.load(path).vim_mode?.should be_false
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
      app.selected.should eq(FanGui::Curve::COLUMNS - 1)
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
      app.curve.levels.should eq(FanGui::Curve::DEFAULT)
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
end
