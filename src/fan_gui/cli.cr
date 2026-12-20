require "option_parser"

module FanGui
  lib LibUser
    fun geteuid : LibC::UidT
  end

  # `fangui [--demo]`: parses arguments and starts the TUI.
  module CLI
    extend self

    def run(args : Array(String)) : Int32
      demo = false
      exit_code : Int32? = nil
      parser = OptionParser.new do |opts|
        opts.banner = <<-TEXT
          fangui #{VERSION} — fan curve for Apple Silicon Macs

          Usage:
            sudo fangui      control the fan (root is needed to write to the SMC)
            fangui           monitor only: edit the curve, see what it would do
            fangui --demo    simulated hardware, nothing is read or written

          Keys: ←/→ temperature, ↑/↓ fan power, / command (/vim, /reset, /help), q quit
          Settings: #{Config.default_path}

          TEXT
        opts.on("--demo", "Run against a simulated fan and sensors") { demo = true }
        opts.on("-v", "--version", "Print the version") do
          puts "fangui #{VERSION}"
          exit_code = 0
        end
        opts.on("-h", "--help", "Show this help") do
          puts opts
          exit_code = 0
        end
        opts.invalid_option do |flag|
          STDERR.puts "fangui: unknown option #{flag}\n\n#{opts}"
          exit_code = 2
        end
      end
      parser.parse(args)

      (code = exit_code) ? code : start(demo)
    end

    private def start(demo : Bool) : Int32
      unless STDIN.tty? && STDOUT.tty?
        STDERR.puts "fangui: needs an interactive terminal"
        return 1
      end

      chip = demo ? "Apple M-series (demo)" : Hardware.chip_name
      unless demo || Hardware.apple_silicon?(chip)
        STDERR.puts "fangui: only Apple Silicon (M-series) Macs are supported (found: #{chip})"
        return 1
      end

      backend = demo ? SMC::FakeBackend.new : SMC::IOKitBackend.new
      hardware = Hardware.new(backend, chip)
      config = Config.load
      curve = Curve.new(config.curve)
      can_write = demo || LibUser.geteuid == 0
      controller = Controller.new(hardware, curve, can_write)
      controller.tick # first reading before the first frame

      app = UI::App.new(config, curve, controller, chip, demo)
      UI::Runner.new(app, controller, hardware).run
      0
    rescue ex : SMC::Error
      STDERR.puts "fangui: #{ex.message}"
      1
    end
  end
end
