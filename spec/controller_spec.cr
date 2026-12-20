require "./spec_helper"

private def controller(temperature : Float64?, levels = FanGui::Curve::DEFAULT, can_write = true,
                       fans = 1, ftst = false, allow_writes = true)
  backend, hardware = SpecHelpers.hardware(temperature, fans: fans, ftst: ftst, allow_writes: allow_writes)
  curve = FanGui::Curve.new(levels)
  {backend, FanGui::Controller.new(hardware, curve, can_write)}
end

describe FanGui::Controller do
  it "leaves the fan to macOS when the column is Auto" do
    backend, controller = controller(45.0) # 50°C column: Auto by default
    controller.tick
    controller.state.should eq(FanGui::Controller::State::Auto)
    controller.active_column.should eq(2)
    controller.level.should be_nil
    backend.writes.should be_empty
  end

  it "takes the fan and writes the target for a fixed level" do
    levels = [nil, nil, nil, 30, 30, 30, 30, 30, 30] of Int32?
    backend, controller = controller(55.0, levels)
    controller.tick
    controller.state.should eq(FanGui::Controller::State::Curve)
    controller.level.should eq(30)
    backend.value("F0Md").should eq(1.0)
    # rate limited: at most 600 RPM/s away from where the fan was (1000 RPM)
    backend.value("F0Tg").should eq(1600.0)
    controller.tick
    controller.targets[0].should be <= 2170.0
  end

  it "reaches the level's RPM after a few ticks" do
    levels = [nil, nil, nil, 30, 30, 30, 30, 30, 30] of Int32?
    backend, controller = controller(55.0, levels)
    3.times { controller.tick(1.0) }
    backend.value("F0Tg").should eq(2170.0)
  end

  it "hands the fan back when the curve goes to Auto" do
    levels = [nil, nil, nil, 30, 30, 30, 30, 30, 30] of Int32?
    backend, controller = controller(55.0, levels)
    controller.tick(1.0)
    backend.temperature = 30.0
    controller.tick(1.0)
    controller.state.should eq(FanGui::Controller::State::Curve) # smoothing: 3°C/s at most
    5.times { controller.tick(2.0) }
    controller.state.should eq(FanGui::Controller::State::Auto)
    backend.value("F0Md").should eq(0.0)
    controller.targets.should be_empty
  end

  it "restores every fan it touched on shutdown" do
    backend, controller = controller(95.0, ftst: true)
    controller.tick
    backend.value("F0Md").should eq(1.0)
    controller.shutdown
    backend.value("F0Md").should eq(0.0)
    backend.value("Ftst").should eq(0.0)
    writes = backend.writes.size
    controller.tick # ignored after shutdown
    backend.writes.size.should eq(writes)
  end

  it "only monitors without root" do
    backend, controller = controller(95.0, can_write: false)
    controller.tick
    controller.state.should eq(FanGui::Controller::State::Monitor)
    controller.level.should eq(100)
    backend.writes.should be_empty
  end

  it "switches to monitor if the SMC refuses writes" do
    _, controller = controller(95.0, allow_writes: false)
    controller.tick
    controller.state.should eq(FanGui::Controller::State::Monitor)
    controller.can_write?.should be_false
    controller.error.to_s.should contain("sudo")
  end

  it "hands back to macOS above the thermal guard" do
    backend, controller = controller(110.0, [100] * FanGui::Curve::COLUMNS)
    controller.tick
    controller.state.should eq(FanGui::Controller::State::Guard)
    backend.writes.should be_empty
  end

  it "hands back to macOS without temperatures" do
    backend, controller = controller(200.0, [100] * FanGui::Curve::COLUMNS)
    controller.tick
    controller.state.should eq(FanGui::Controller::State::NoSensors)
    backend.writes.should be_empty
  end

  it "does nothing on a fanless Mac" do
    backend, controller = controller(80.0, fans: 0)
    controller.tick
    controller.state.should eq(FanGui::Controller::State::NoFans)
    backend.writes.should be_empty
  end

  it "re-takes a fan the SMC reset to auto (after sleep)" do
    backend, controller = controller(95.0)
    controller.tick
    backend.set("F0Md", 0.0)
    controller.tick
    backend.value("F0Md").should eq(1.0)
  end

  it "rate limits changes" do
    FanGui::Controller.rate_limited(1000.0, 3000.0, 600.0).should eq(1600.0)
    FanGui::Controller.rate_limited(3000.0, 1000.0, 600.0).should eq(2400.0)
    FanGui::Controller.rate_limited(1000.0, 1200.0, 600.0).should eq(1200.0)
  end

  describe "following the temperature down" do
    # The user's curve: 40°C column (30-40°C) Auto, 50°C column (40-50°C) 10%.
    levels = [nil, nil, 10, 30, 100, 100, 100, 100, 100] of Int32?

    it "goes back to Auto below 40°C once the step-down delay has passed" do
      backend, controller = controller(45.0, levels)
      controller.tick(1.0)
      controller.active_column.should eq(2)
      controller.state.should eq(FanGui::Controller::State::Curve)

      backend.temperature = 35.0
      controller.tick(1.0) # smoothed to ~42°C: still the 50°C column
      controller.step_down_column.should be_nil
      controller.tick(1.0) # ~39°C: below 40°C, the delay starts
      controller.active_column.should eq(2)
      controller.step_down_column.should eq(1)
      controller.step_down_in.should eq(FanGui::Controller::STEP_DOWN_DELAY)

      4.times { controller.tick(1.0) }
      controller.active_column.should eq(2)
      controller.step_down_in.should eq(1.0)
      controller.tick(1.0)
      controller.active_column.should eq(1)
      controller.state.should eq(FanGui::Controller::State::Auto)
      backend.value("F0Md").should eq(0.0) # back to macOS
      controller.step_down_column.should be_nil
      controller.step_down_in.should be_nil
    end

    it "steps up at once" do
      backend, controller = controller(35.0, levels)
      controller.tick(1.0)
      controller.state.should eq(FanGui::Controller::State::Auto)
      backend.temperature = 45.0
      controller.tick(1.0) # ~38°C
      controller.tick(1.0) # ~41°C: the 50°C column right away
      controller.active_column.should eq(2)
      controller.state.should eq(FanGui::Controller::State::Curve)
    end

    it "ignores a dip shorter than the delay" do
      backend, controller = controller(41.0, levels)
      controller.tick(1.0)
      backend.temperature = 38.0
      controller.tick(1.0)
      controller.step_down_column.should eq(1)
      backend.temperature = 41.0
      controller.tick(1.0)
      controller.step_down_column.should be_nil
      controller.active_column.should eq(2)
      backend.writes.count { |write| write == {"F0Md", 0.0} }.should eq(0) # never handed back
    end
  end

  describe "fangui stop / start" do
    it "hands the fans back while stopped and keeps the curve" do
      levels = [nil, nil, nil, 30, 30, 30, 30, 30, 30] of Int32?
      backend, controller = controller(55.0, levels)
      controller.tick
      backend.value("F0Md").should eq(1.0)

      controller.deactivate
      controller.active?.should be_false
      controller.state.should eq(FanGui::Controller::State::Stopped)
      backend.value("F0Md").should eq(0.0)
      controller.tick
      controller.state.should eq(FanGui::Controller::State::Stopped)
      backend.value("F0Md").should eq(0.0)
      controller.status.curve.should eq(levels)

      controller.activate
      controller.tick
      controller.state.should eq(FanGui::Controller::State::Curve)
      backend.value("F0Md").should eq(1.0)
    end

    it "applies a replaced curve" do
      backend, controller = controller(55.0) # 60°C column: 20% by default
      controller.tick
      controller.level.should eq(20)
      controller.replace_curve([nil, nil, nil, nil, nil, nil, nil, nil, nil] of Int32?)
      controller.tick
      controller.state.should eq(FanGui::Controller::State::Auto)
      backend.value("F0Md").should eq(0.0)
    end
  end

  it "round-trips its status through JSON (what the daemon sends)" do
    _, controller = controller(55.0)
    controller.tick
    status = FanGui::Status.from_json(controller.status.to_json)
    status.state.should eq(controller.state)
    status.active_column.should eq(controller.active_column)
    status.level.should eq(20)
    status.curve.should eq(FanGui::Curve::DEFAULT)
    status.fans.first.max.should eq(4900.0)
    status.temperatures.control.should eq(controller.temperatures.control)
    status.targets.should eq(controller.targets)
    status.can_write?.should be_true
    status.step_down_column.should be_nil
  end
end
