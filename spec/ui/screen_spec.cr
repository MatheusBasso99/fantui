require "../spec_helper"

private def render(width : Int32, height : Int32, temperature = 57.0, vim = false, demo = false,
                   daemon = false, active = true)
  _, hardware = SpecHelpers.hardware(temperature: temperature)
  curve = FanGui::Curve.new
  controller = FanGui::Controller.new(hardware, curve, true)
  controller.deactivate unless active
  controller.tick
  state = FanGui::UI::ScreenState.new(chip: "Apple M4", demo: demo, vim_mode: vim, curve: curve,
    selected: 3, status: controller.status, daemon: daemon, command: nil, notice: nil, help: false)
  canvas = FanGui::TUI::Canvas.new(width, height)
  FanGui::UI::Screen.new(canvas, state).draw
  canvas.to_lines
end

describe FanGui::UI::Screen do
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
    text.should contain("┛")
    text.should contain("◉") # selected point
  end

  it "fits the smallest supported terminal" do
    lines = render(FanGui::UI::Screen::MIN_WIDTH, FanGui::UI::Screen::MIN_HEIGHT)
    lines.join('\n').should contain("100°C<")
    lines.join('\n').should_not contain("needs a")
  end

  it "asks for a bigger terminal when too small" do
    render(60, 20).join('\n').should contain("fangui needs a 72×24 terminal")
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
