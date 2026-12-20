require "../spec_helper"

# A demo daemon serving on a temp socket for the block.
private def with_daemon(&)
  dir = File.tempname("fantui-session")
  Dir.mkdir_p(dir)
  _, hardware = SpecHelpers.hardware(55.0)
  store = Fantui::Daemon::StateStore.new(Path.new(dir, "state.json"))
  server = Fantui::Daemon::Server.new(hardware, store, File.join(dir, "d.sock"), IO::Memory.new)
  done = Channel(Nil).new
  spawn do
    server.run
    done.send(nil)
  end
  sleep 50.milliseconds
  yield Fantui::Daemon::Client.new(server.socket_path), server
ensure
  if server
    server.shutdown
    done.try(&.receive)
  end
  FileUtils.rm_rf(dir) if dir
end

describe Fantui::UI::RemoteSession do
  it "sends edits to the daemon and leaves the curve on when closed" do
    with_daemon do |client, server|
      session = Fantui::UI::RemoteSession.new(client, client.start)
      session.daemon?.should be_true
      session.notice.should be_nil

      curve = [nil, nil, nil, 70, 70, 70, 70, 70, 70] of Int32?
      session.curve_changed(curve).should be_nil
      server.controller.status.curve.should eq(curve)

      session.delay_changed(4, 9).should be_nil
      server.controller.delay_up.should eq(4)
      session.status.delay_down.should eq(9)
      session.delay_changed(4, 999).to_s.should contain("invalid delay")

      client.stop
      session.finish
      server.controller.active?.should be_true
      session.farewell.to_s.should contain("fantui stop")
    end
  end

  it "warns when the daemon is another version" do
    with_daemon do |client|
      status = client.status
      status.version = "0.0.1"
      Fantui::UI::RemoteSession.new(client, status).notice.to_s.should contain("sudo fantui install")
    end
  end

  it "reports a daemon that went away instead of crashing" do
    status = with_daemon(&.status)
    session = Fantui::UI::RemoteSession.new(Fantui::Daemon::Client.new("/nonexistent/fantui.sock"), status)
    session.curve_changed(Fantui::Curve::DEFAULT.dup).should_not be_nil
    session.finish
    session.farewell.to_s.should contain("could not reach the daemon")
  end
end

describe Fantui::UI::LocalSession do
  it "drives the fans itself and hands them back when closed" do
    backend, hardware = SpecHelpers.hardware(55.0)
    controller = Fantui::Controller.new(hardware, Fantui::Curve.new, true)
    controller.tick
    session = Fantui::UI::LocalSession.new(controller, hardware)
    session.daemon?.should be_false
    backend.value("F0Md").should eq(1.0)
    session.finish
    backend.value("F0Md").should eq(0.0)
  end

  it "hands curve edits to the controller" do
    _, hardware = SpecHelpers.hardware(55.0)
    controller = Fantui::Controller.new(hardware, Fantui::Curve.new, true)
    session = Fantui::UI::LocalSession.new(controller, hardware)
    curve = [nil, nil, nil, 70, 70, 70, 70, 70, 70] of Int32?
    session.curve_changed(curve).should be_nil
    controller.status.curve.should eq(curve)
    session.finish
  end
end
