require "../spec_helper"

alias State = FanGui::Controller::State

# A demo daemon on a temp socket and state file, run in a fiber.
private def with_server(temperature = 55.0, &)
  dir = File.tempname("fangui-daemon")
  Dir.mkdir_p(dir)
  backend, hardware = SpecHelpers.hardware(temperature)
  store = FanGui::Daemon::StateStore.new(Path.new(dir, "state.json"))
  log = IO::Memory.new
  server = FanGui::Daemon::Server.new(hardware, store, File.join(dir, "d.sock"), log)
  yield server, backend, store, log
ensure
  FileUtils.rm_rf(dir) if dir
end

private def request(server, command, curve = nil)
  server.handle(FanGui::Daemon::Request.new(command, curve))
end

describe FanGui::Daemon::Server do
  it "answers status" do
    with_server do |server|
      response = request(server, "status")
      response.ok?.should be_true
      response.status.try(&.active?).should be_true
    end
  end

  it "stops (fans back to macOS) and starts again, and remembers it" do
    with_server do |server, backend, store, log|
      server.controller.tick
      backend.value("F0Md").should eq(1.0) # 60°C column: 20%

      request(server, "stop").status.try(&.state).should eq(State::Stopped)
      backend.value("F0Md").should eq(0.0)
      store.load.active?.should be_false
      log.to_s.should contain("stopped by fangui stop")

      request(server, "start").status.try(&.active?).should be_true
      server.controller.tick
      backend.value("F0Md").should eq(1.0)
      store.load.active?.should be_true
    end
  end

  it "comes back stopped after a restart if it was stopped" do
    with_server do |server, _, store|
      request(server, "stop")
      _, hardware = SpecHelpers.hardware(55.0)
      again = FanGui::Daemon::Server.new(hardware, store, "unused.sock", IO::Memory.new)
      again.controller.active?.should be_false
    end
  end

  it "takes a new curve and saves it" do
    with_server do |server, _, store|
      curve = [nil, nil, nil, 50, 50, 50, 50, 50, 50] of Int32?
      request(server, "set_curve", curve).status.try(&.curve).should eq(curve)
      store.load.curve.should eq(curve)
      request(server, "set_curve", [1, 2] of Int32?).error.should eq("invalid curve")
      request(server, "set_curve").ok?.should be_false
    end
  end

  it "rejects unknown commands and garbage" do
    with_server do |server|
      request(server, "explode").error.should eq("unknown command 'explode'")
      server.handle_line("{nope").error.to_s.should start_with("bad request")
      server.handle_line(%({"curve":[]})).error.to_s.should start_with("bad request")
      server.handle_line(nil).error.should eq("empty request")
    end
  end

  it "only lets root, itself and the user at the screen in" do
    FanGui::Daemon::Server.authorized?(0_u32, 0_u32, 501_u32).should be_true
    FanGui::Daemon::Server.authorized?(501_u32, 0_u32, 501_u32).should be_true
    FanGui::Daemon::Server.authorized?(502_u32, 0_u32, 501_u32).should be_false
    FanGui::Daemon::Server.authorized?(502_u32, 0_u32, nil).should be_false
    FanGui::Daemon::Server.authorized?(nil, 0_u32, 501_u32).should be_false
  end

  it "serves the client over its socket and cleans up on shutdown" do
    with_server do |server, backend|
      done = Channel(Nil).new
      spawn do
        server.run
        done.send(nil)
      end
      sleep 50.milliseconds
      client = FanGui::Daemon::Client.new(server.socket_path)

      client.status.version.should eq(FanGui::VERSION)
      client.stop.state.should eq(State::Stopped)
      client.start.active?.should be_true
      client.apply_curve([nil, nil, nil, 40, 40, 40, 40, 40, 40] of Int32?).curve[3].should eq(40)

      server.shutdown
      done.receive
      File.exists?(server.socket_path).should be_false
      backend.value("F0Md").should eq(0.0)
      expect_raises(FanGui::Daemon::Unreachable) { client.status }
    end
  end
end
