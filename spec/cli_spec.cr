require "./spec_helper"

private def status(version = Fangui::VERSION) : Fangui::Status
  Fangui::Status.new.tap do |status|
    status.version = version
    status.state = Fangui::Controller::State::Curve
    status.curve = [nil, nil, 10, 30, 100, 100, 100, 100, 100] of Int32?
    status.effective_temperature = 39.2
    status.active_column = 2
    status.level = 10
  end
end

describe Fangui::CLI do
  it "reports what the daemon is doing" do
    report = Fangui::CLI.describe(status, :status)
    report.should contain("curve on")
    report.should contain("temperature  39.2°C")
    report.should contain("column       50°C → 10%")
    report.should contain("delay        heating 0s, cooling 5s")
    report.should_not contain("update")
  end

  it "counts down to the lower level while the step-down delay runs" do
    pending = status
    pending.pending_column = 1
    pending.pending_in = 4.2
    Fangui::CLI.describe(pending, :status).should contain("50°C → 10% (Auto in 5s)")
  end

  it "tells to reinstall a daemon of another version" do
    Fangui::CLI.describe(status("0.2.0"), :status)
      .should contain("the daemon is 0.2.0, this is #{Fangui::VERSION}: sudo fangui install")
  end
end
