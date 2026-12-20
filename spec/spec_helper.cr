require "spec"
require "file_utils"
require "../src/fangui"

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
                    allow_writes = true) : {Fangui::SMC::FakeBackend, Fangui::Hardware}
    backend = Fangui::SMC::FakeBackend.new(fans: fans, ftst: ftst, allow_writes: allow_writes,
      temperature: temperature)
    {backend, Fangui::Hardware.new(backend, "Apple M4")}
  end

  def self.key(code : Fangui::TUI::KeyCode) : Fangui::TUI::Key
    Fangui::TUI::Key.new(code)
  end

  def self.char(value : Char) : Fangui::TUI::Key
    Fangui::TUI::Key.new(Fangui::TUI::KeyCode::Char, value)
  end
end
