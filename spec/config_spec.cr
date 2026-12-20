require "./spec_helper"

describe Fangui::Config do
  it "starts with vim mode off and the default curve" do
    SpecHelpers.with_config_path do |path|
      config = Fangui::Config.load(path)
      config.vim_mode?.should be_false
      config.curve.should eq(Fangui::Curve::DEFAULT)
      config.warning.should be_nil
    end
  end

  it "saves and loads vim mode and the curve" do
    SpecHelpers.with_config_path do |path|
      config = Fangui::Config.load(path)
      config.vim_mode = true
      config.curve = [nil, 30, 30, 30, 30, 30, 30, 30, 30] of Int32?
      config.save

      loaded = Fangui::Config.load(path)
      loaded.vim_mode?.should be_true
      loaded.curve.should eq([nil, 30, 30, 30, 30, 30, 30, 30, 30])
      File.read(path).should contain(%("vim_mode": true))
    end
  end

  it "saves and loads the theme, the layout and the delays" do
    SpecHelpers.with_config_path do |path|
      config = Fangui::Config.load(path)
      config.theme.should eq("fangui")
      config.layout.should eq("default")
      config.delay_up.should eq(0)
      config.delay_down.should eq(5)
      config.theme = "monokai"
      config.layout = "zen"
      config.delay_up = 3
      config.delay_down = 20
      config.save

      loaded = Fangui::Config.load(path)
      loaded.theme.should eq("monokai")
      loaded.layout.should eq("zen")
      loaded.delay_up.should eq(3)
      loaded.delay_down.should eq(20)
    end
  end

  it "replaces delays that are out of range" do
    SpecHelpers.with_config_path do |path|
      Dir.mkdir_p(path.parent)
      File.write(path, %({"delay_up": -1, "delay_down": 100000}))
      loaded = Fangui::Config.load(path)
      loaded.delay_up.should eq(0)
      loaded.delay_down.should eq(5)
    end
  end

  it "falls back to defaults on a broken file" do
    SpecHelpers.with_config_path do |path|
      Dir.mkdir_p(path.parent)
      File.write(path, "{not json")
      config = Fangui::Config.load(path)
      config.curve.should eq(Fangui::Curve::DEFAULT)
      config.warning.should_not be_nil
    end
  end

  it "replaces an invalid curve but keeps the rest" do
    SpecHelpers.with_config_path do |path|
      Dir.mkdir_p(path.parent)
      File.write(path, %({"vim_mode": true, "curve": [null, 15]}))
      config = Fangui::Config.load(path)
      config.vim_mode?.should be_true
      config.curve.should eq(Fangui::Curve::DEFAULT)
      config.warning.to_s.should contain("invalid")
    end
  end

  it "lives in ~/.config/fangui" do
    Fangui::Config.default_path.to_s.should end_with("fangui/config.json")
  end
end
