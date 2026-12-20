require "spec"
require "file_utils"
require "../src/fan_gui"

module SpecHelpers
  # A fresh config path in a temp dir, removed after the block.
  def self.with_config_path(&)
    dir = File.tempname("fangui-spec")
    Dir.mkdir_p(dir)
    yield Path.new(dir, "fangui", "config.json")
  ensure
    FileUtils.rm_rf(dir) if dir
  end

  def self.hardware(temperature : Float64? = 50.0, *, fans = 1, ftst = false,
                    allow_writes = true) : {FanGui::SMC::FakeBackend, FanGui::Hardware}
    backend = FanGui::SMC::FakeBackend.new(fans: fans, ftst: ftst, allow_writes: allow_writes,
      temperature: temperature)
    {backend, FanGui::Hardware.new(backend, "Apple M4")}
  end

  def self.key(code : FanGui::TUI::KeyCode) : FanGui::TUI::Key
    FanGui::TUI::Key.new(code)
  end

  def self.char(value : Char) : FanGui::TUI::Key
    FanGui::TUI::Key.new(FanGui::TUI::KeyCode::Char, value)
  end
end
