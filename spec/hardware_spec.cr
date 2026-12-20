require "./spec_helper"

describe Fangui::Hardware do
  it "discovers CPU, GPU and memory sensors" do
    _, hardware = SpecHelpers.hardware(temperature: 60.0)
    hardware.cpu_keys.should_not be_empty
    hardware.gpu_keys.should_not be_empty
    hardware.memory_keys.should eq(["Tm0p"])

    temps = hardware.temperatures
    (temps.cpu || 0.0).should be_close(60.0, 2.5)
    temps.gpu.should eq(54.0)
    temps.memory.should eq(48.0)
    temps.control.should eq(temps.cpu)
  end

  it "reads the fans" do
    _, hardware = SpecHelpers.hardware
    hardware.fan_count.should eq(1)
    fan = hardware.fan(0)
    fan.min.should eq(1000.0)
    fan.max.should eq(4900.0)
    fan.mode.should eq(Fangui::FanMode::Auto)
  end

  it "unlocks with the mode key alone when there is no Ftst (M4 on macOS 27, M5)" do
    backend, hardware = SpecHelpers.hardware
    hardware.unlock(0)
    backend.writes.should eq([{"F0Md", 1.0}])
    hardware.restore(0)
    backend.writes.last.should eq({"F0Md", 0.0})
  end

  it "uses the Ftst unlock when the key exists (M1-M4)" do
    backend, hardware = SpecHelpers.hardware(ftst: true)
    hardware.unlock(0)
    backend.writes.should eq([{"Ftst", 1.0}, {"F0Md", 1.0}])
    hardware.restore(0)
    backend.writes[-2..].should eq([{"F0Md", 0.0}, {"Ftst", 0.0}])
  end

  it "clamps targets to the fan's range" do
    backend, hardware = SpecHelpers.hardware
    hardware.set_target(0, 9000.0).should eq(4900.0)
    hardware.set_target(0, 10.0).should eq(1000.0)
    backend.value("F0Tg").should eq(1000.0)
  end

  it "recognises Apple Silicon" do
    Fangui::Hardware.apple_silicon?("Apple M4").should be_true
    Fangui::Hardware.apple_silicon?("Intel(R) Core(TM) i9").should be_false
  end

  it "reads the M-series generation, including chips newer than M5" do
    Fangui::Hardware.generation("Apple M1").should eq(1)
    Fangui::Hardware.generation("Apple M4 Pro").should eq(4)
    Fangui::Hardware.generation("Apple M6").should eq(6)
    Fangui::Hardware.generation("Apple M10 Max").should eq(10)
    Fangui::Hardware.generation("Intel(R) Core(TM) i9").should be_nil
    Fangui::Hardware.generation("Apple Mystery").should be_nil
  end
end
