require "../spec_helper"

# A demo daemon serving on a temp socket for the block.
private def with_daemon(&)
  dir = File.tempname("fangui-session")
  Dir.mkdir_p(dir)
  _, hardware = SpecHelpers.hardware(55.0)
  store = FanGui::Daemon::StateStore.new(Path.new(dir, "state.json"))
  server = FanGui::Daemon::Server.new(hardware, store, File.join(dir, "d.sock"), IO::Memory.new)
  done = Channel(Nil).new
  spawn do
    server.run
    done.send(nil)
  end
  sleep 50.milliseconds
  yield FanGui::Daemon::Client.new(server.socket_path), server
ensure
  if server
    server.shutdown
    done.try(&.receive)
  end
  FileUtils.rm_rf(dir) if dir
end

describe FanGui::UI::RemoteSession do
  it "sends edits to the daemon and leaves the curve on when closed" do
    with_daemon do |client, server|
      session = FanGui::UI::RemoteSession.new(client, client.start)
      session.daemon?.should be_true
      session.notice.should be_nil

      curve = [nil, nil, nil, 70, 70, 70, 70, 70, 70] of Int32?
      session.curve_changed(curve).should be_nil
      server.controller.status.curve.should eq(curve)

      client.stop
      session.finish
      server.controller.active?.should be_true
      session.farewell.to_s.should contain("fangui stop")
    end
  end

  it "warns when the daemon is another version" do
    with_daemon do |client|
      status = client.status
      status.version = "0.0.1"
      FanGui::UI::RemoteSession.new(client, status).notice.to_s.should contain("sudo fangui install")
    end
  end

  it "reports a daemon that went away instead of crashing" do
    status = with_daemon(&.status)
    session = FanGui::UI::RemoteSession.new(FanGui::Daemon::Client.new("/nonexistent/fangui.sock"), status)
    session.curve_changed(FanGui::Curve::DEFAULT.dup).should_not be_nil
    session.finish
    session.farewell.to_s.should contain("could not reach the daemon")
  end
end

describe FanGui::UI::LocalSession do
  it "drives the fans itself and hands them back when closed" do
    backend, hardware = SpecHelpers.hardware(55.0)
    controller = FanGui::Controller.new(hardware, FanGui::Curve.new, true)
    controller.tick
    session = FanGui::UI::LocalSession.new(controller, hardware)
    session.daemon?.should be_false
    backend.value("F0Md").should eq(1.0)
    session.finish
    backend.value("F0Md").should eq(0.0)
  end
end
