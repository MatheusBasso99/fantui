require "../spec_helper"

private def theme(name : String) : Fantui::TUI::Palette
  Fantui::TUI::Themes.find(name) || raise "no theme #{name}"
end

private def render(width : Int32, height : Int32, temperature = 57.0, vim = false, demo = false,
                   daemon = false, active = true, layout = Fantui::UI::Layout::Default,
                   history = Deque(Fantui::UI::Sample).new)
  _, hardware = SpecHelpers.hardware(temperature: temperature)
  curve = Fantui::Curve.new
  controller = Fantui::Controller.new(hardware, curve, true)
  controller.deactivate unless active
  controller.tick
  state = Fantui::UI::ScreenState.new(chip: "Apple M4", demo: demo, vim_mode: vim, curve: curve,
    selected: 3, status: controller.status, daemon: daemon, command: nil, notice: nil, help: false,
    layout: layout, history: history)
  canvas = Fantui::TUI::Canvas.new(width, height)
  Fantui::UI::Screen.new(canvas, state).draw
  canvas.to_lines
end

private def chart(levels = Fantui::Curve::DEFAULT, &)
  canvas = Fantui::TUI::Canvas.new(110, 30)
  view = Fantui::UI::ChartView.new(canvas, 0, 0, 110, 30)
  view.draw(Fantui::UI::ChartView::Frame.new(curve: Fantui::Curve.new(levels), selected: 0,
    active_column: nil, temperature: nil))
  yield view, canvas
end

describe Fantui::UI::ChartView do
  it "is a ruler: a temperature sits on the tick of its own label" do
    chart do |view|
      view.temperature_x(30.0).should eq(view.tick_x(0)) # <30°C
      view.temperature_x(40.0).should eq(view.tick_x(1))
      view.temperature_x(100.0).should eq(view.tick_x(7))
      view.temperature_x(39.5).should be < view.tick_x(1)
      view.temperature_x(39.5).should be > view.tick_x(0)
      view.temperature_x(42.0).should be > view.tick_x(1)
      view.temperature_x(55.0).should eq((view.tick_x(2) + view.tick_x(3)) // 2)
    end
  end

  it "steps to the next level exactly at the tick where a column ends" do
    chart do |view, canvas|
      # default curve: 50°C column Auto, 60°C column 20%
      tick = view.tick_x(2)
      canvas[tick, view.level_row(0)].char.should eq('○') # the 50°C point, where the riser starts
      canvas[tick, view.level_row(1)].char.should eq('┃')
      canvas[tick, view.level_row(2)].char.should eq('┏')
      canvas[tick - 1, view.level_row(0)].char.should eq('━')
      canvas[tick + 1, view.level_row(2)].char.should eq('━')
    end
  end
end

describe Fantui::UI::Screen do
  it "draws every axis label of the full scale" do
    text = render(110, 34).join('\n')
    %w[Auto 10% 20% 30% 40% 50% 60% 70% 80% 90% 100%].each { |label| text.should contain("#{label} ┤") }
    %w[<30°C 40°C 50°C 60°C 70°C 80°C 90°C 100°C 100°C<].each { |label| text.should contain(label) }
  end

  it "shows the cards and the current temperature" do
    text = render(110, 34, temperature: 57.0).join('\n')
    %w[Fan Temperatures Control].each { |title| text.should contain("╭─ #{title} ") }
    text.should match(/Curve +5\d\.\d°C/)
    text.should contain("Now     60°C → 20%")
  end

  it "draws the step line with corners" do
    text = render(110, 34).join('\n')
    text.should contain("┏")
    text.should contain("┃")
    text.should contain("○") # Auto point
    text.should contain("●") # fixed-level point
    text.should contain("◉") # selected point
  end

  it "fits the smallest supported terminal" do
    lines = render(Fantui::UI::Screen::MIN_WIDTH, Fantui::UI::Screen::MIN_HEIGHT)
    lines.join('\n').should_not contain("needs a")
    # narrow columns: the labels drop their unit instead of touching
    lines[-3].should contain("90    100    100<")
    render(80, Fantui::UI::Screen::MIN_HEIGHT)[-3].should contain("90°C   100°C  100°C<")
  end

  it "asks for a bigger terminal when too small" do
    render(60, 20).join('\n').should contain("fantui needs a 72×24 terminal")
  end

  it "counts down to the lower level while the step-down delay runs" do
    _, hardware = SpecHelpers.hardware(temperature: 39.2)
    curve = Fantui::Curve.new([nil, nil, 10, 30, 100, 100, 100, 100, 100] of Int32?)
    controller = Fantui::Controller.new(hardware, curve, true)
    controller.tick
    status = controller.status
    status.active_column = 2 # came down from above 40°C
    status.level = 10
    status.pending_column = 1
    status.pending_in = 2.4
    state = Fantui::UI::ScreenState.new(chip: "Apple M4", demo: false, vim_mode: false, curve: curve,
      selected: 2, status: status, daemon: true, command: nil, notice: nil, help: false)
    canvas = Fantui::TUI::Canvas.new(110, 34)
    Fantui::UI::Screen.new(canvas, state).draw
    canvas.to_lines.join('\n').should contain("Now     50°C → 10%  Auto in 3s")
  end

  it "shows vim hints and badges" do
    text = render(110, 34, vim: true, demo: true).join('\n')
    text.should contain(" VIM ")
    text.should contain(" DEMO ")
    text.should contain("h/l temperature")
    text.should contain("k/j power")
  end

  it "says when the daemon drives the fans and closing keeps the curve" do
    text = render(110, 34, daemon: true).join('\n')
    text.should contain(" DAEMON ")
    text.should contain("quit (curve keeps running)")
  end

  it "shows the fans handed back after fantui stop" do
    text = render(110, 34, daemon: true, active: false).join('\n')
    text.should contain("STOPPED · macOS")
    text.should contain("stopped (fantui start)")
  end

  it "shows the delays on the Control card" do
    render(110, 30).join('\n').should contain("Control · delay ↑0s ↓5s")
  end

  describe "layouts" do
    it "draws every layout at its smallest size, and asks for more below it" do
      Fantui::UI::Layout.each do |layout|
        width, height = Fantui::UI::Screen.min_size(layout)
        text = render(width, height, layout: layout).join('\n')
        text.should_not contain("fantui needs")
        render(width - 1, height, layout: layout).join('\n').should contain("fantui needs a #{width}×#{height} terminal")
      end
    end

    it "shows only the curve in the curve and zen layouts" do
      curve = render(100, 30, layout: Fantui::UI::Layout::Curve).join('\n')
      curve.should contain("Fan curve")
      curve.should contain("q quit")
      curve.should_not contain("Temperatures")

      zen = render(100, 30, layout: Fantui::UI::Layout::Zen).join('\n')
      zen.should contain("Fan curve")
      zen.should_not contain("q quit")
      zen.should_not contain("Apple M4")
    end

    it "sums the cards up in one line in the compact layout" do
      lines = render(110, 30, layout: Fantui::UI::Layout::Compact)
      lines[1].should contain("RPM")
      lines[1].should contain("CPU")
      lines[1].should contain("60°C → 20%")
      lines[1].should contain("delay ↑0s ↓5s")
      lines.join('\n').should_not contain("Temperatures")
    end

    it "stacks the cards beside the curve in the side layout" do
      lines = render(120, 30, layout: Fantui::UI::Layout::Side)
      lines[1].should contain("Fan ─")
      lines[7].should contain("Temperatures")
      lines[13].should contain("Control")
      lines.join('\n').should contain("Fan curve")
    end

    it "draws the history in the full and stats layouts" do
      history = Deque(Fantui::UI::Sample).new
      30.times { |i| history << Fantui::UI::Sample.new(40.0 + i, i / 30.0) }
      full = render(110, 34, layout: Fantui::UI::Layout::Full, history: history).join('\n')
      full.should contain("History · last 60s")
      full.should contain("40–69°C")
      full.should contain("█")
      full.should contain("Fan curve")

      stats = render(110, 30, layout: Fantui::UI::Layout::Stats, history: history).join('\n')
      stats.should contain("History")
      stats.should_not contain("Fan curve")
      render(110, 30, layout: Fantui::UI::Layout::Stats).join('\n').should contain("collecting…")
    end
  end

  it "paints a theme's background on every cell" do
    theme = theme("monokai")
    _, hardware = SpecHelpers.hardware(temperature: 57.0)
    curve = Fantui::Curve.new
    controller = Fantui::Controller.new(hardware, curve, true)
    controller.tick
    state = Fantui::UI::ScreenState.new(chip: "Apple M4", demo: false, vim_mode: false, curve: curve,
      selected: 3, status: controller.status, daemon: false, command: nil, notice: nil, help: false, theme: theme)
    canvas = Fantui::TUI::Canvas.new(100, 30, theme.base)
    Fantui::UI::Screen.new(canvas, state).draw
    30.times { |y| 100.times { |x| canvas[x, y].style.bg.should_not be_nil } }
    canvas[0, 29].style.bg.should eq(theme.bg)
  end
end
