require "../spec_helper"

private def render(width : Int32, height : Int32, temperature = 57.0, vim = false, demo = false,
                   daemon = false, active = true)
  _, hardware = SpecHelpers.hardware(temperature: temperature)
  curve = Fangui::Curve.new
  controller = Fangui::Controller.new(hardware, curve, true)
  controller.deactivate unless active
  controller.tick
  state = Fangui::UI::ScreenState.new(chip: "Apple M4", demo: demo, vim_mode: vim, curve: curve,
    selected: 3, status: controller.status, daemon: daemon, command: nil, notice: nil, help: false)
  canvas = Fangui::TUI::Canvas.new(width, height)
  Fangui::UI::Screen.new(canvas, state).draw
  canvas.to_lines
end

private def chart(levels = Fangui::Curve::DEFAULT, &)
  canvas = Fangui::TUI::Canvas.new(110, 30)
  view = Fangui::UI::ChartView.new(canvas, 0, 0, 110, 30)
  view.draw(Fangui::UI::ChartView::Frame.new(curve: Fangui::Curve.new(levels), selected: 0,
    active_column: nil, temperature: nil))
  yield view, canvas
end

describe Fangui::UI::ChartView do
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

describe Fangui::UI::Screen do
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
    lines = render(Fangui::UI::Screen::MIN_WIDTH, Fangui::UI::Screen::MIN_HEIGHT)
    lines.join('\n').should contain("100°C<")
    lines.join('\n').should_not contain("needs a")
  end

  it "asks for a bigger terminal when too small" do
    render(60, 20).join('\n').should contain("fangui needs a 72×24 terminal")
  end

  it "counts down to the lower level while the step-down delay runs" do
    _, hardware = SpecHelpers.hardware(temperature: 39.2)
    curve = Fangui::Curve.new([nil, nil, 10, 30, 100, 100, 100, 100, 100] of Int32?)
    controller = Fangui::Controller.new(hardware, curve, true)
    controller.tick
    status = controller.status
    status.active_column = 2 # came down from above 40°C
    status.level = 10
    status.step_down_column = 1
    status.step_down_in = 2.4
    state = Fangui::UI::ScreenState.new(chip: "Apple M4", demo: false, vim_mode: false, curve: curve,
      selected: 2, status: status, daemon: true, command: nil, notice: nil, help: false)
    canvas = Fangui::TUI::Canvas.new(110, 34)
    Fangui::UI::Screen.new(canvas, state).draw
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

  it "shows the fans handed back after fangui stop" do
    text = render(110, 34, daemon: true, active: false).join('\n')
    text.should contain("STOPPED · macOS")
    text.should contain("stopped (fangui start)")
  end
end
