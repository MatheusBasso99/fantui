require "json"
require "system/user"

module Fangui
  # Settings kept between runs in `~/.config/fangui/config.json`:
  # vim mode, theme, layout, the fan curve (`null` = Auto, otherwise
  # percent) and the seconds the curve waits before following the temperature.
  class Config
    include JSON::Serializable

    @[JSON::Field(key: "vim_mode")]
    property? vim_mode : Bool = false

    property theme : String = "fangui"
    property layout : String = "default"
    property curve : Array(Int32?) = Curve::DEFAULT.dup
    property delay_up : Int32 = Controller::DEFAULT_DELAY_UP
    property delay_down : Int32 = Controller::DEFAULT_DELAY_DOWN

    @[JSON::Field(ignore: true)]
    property path : Path = Config.default_path

    # Set when the file existed but could not be used.
    @[JSON::Field(ignore: true)]
    getter warning : String?

    def initialize(@path : Path = Config.default_path)
    end

    # Reads and writes happen with the rights of the user behind `sudo`
    # (see `Privileges.as_real_user`), never as root.
    def self.load(path : Path = default_path) : Config
      Privileges.as_real_user { read(path) }
    end

    private def self.read(path : Path) : Config
      return new(path) unless File.exists?(path)

      config = from_json(File.read(path))
      config.path = path
      unless Curve.valid?(config.curve)
        config.curve = Curve::DEFAULT.dup
        config.warn("saved curve was invalid, using the default one")
      end
      config.delay_up = Controller::DEFAULT_DELAY_UP unless Controller.valid_delay?(config.delay_up)
      config.delay_down = Controller::DEFAULT_DELAY_DOWN unless Controller.valid_delay?(config.delay_down)
      config
    rescue ex : JSON::ParseException | JSON::SerializableError | File::Error
      new(path).tap(&.warn("could not read #{path}: #{ex.message}"))
    end

    # Writes atomically (temp file + rename).
    def save : Nil
      Privileges.as_real_user do
        Dir.mkdir_p(path.parent)
        temp = Path.new("#{path}.tmp")
        File.write(temp, to_pretty_json + "\n")
        File.rename(temp, path)
      end
    end

    def warn(message : String) : Nil
      @warning = message
    end

    def self.default_path : Path
      base = if (xdg = ENV["XDG_CONFIG_HOME"]?) && !xdg.empty? && !ENV.has_key?("SUDO_USER")
               Path.new(xdg)
             else
               Path.new(real_home, ".config")
             end
      base / "fangui" / "config.json"
    end

    # Home of the person at the keyboard, even under `sudo`.
    def self.real_home : String
      if (user = ENV["SUDO_USER"]?) && (account = System::User.find_by?(name: user))
        account.home_directory
      else
        Path.home.to_s
      end
    end
  end
end
