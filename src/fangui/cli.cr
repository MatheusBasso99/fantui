require "option_parser"

module Fangui
  # `fangui [command] [--demo]`
  module CLI
    extend self

    USAGE = <<-TEXT
      fangui #{VERSION} — fan curve for Apple Silicon Macs

      Usage:
        fangui                  open the curve editor; the curve keeps running after you quit
        fangui stop             hand the fans back to macOS (until fangui / fangui start)
        fangui start            turn the curve back on without opening the editor
        fangui status           what the daemon is doing
        sudo fangui install     install or update the background daemon (once)
        sudo fangui uninstall   remove the daemon; the fans go back to macOS
        fangui --demo           editor on a simulated fan, nothing is read or written

      Editor keys: ←/→ temperature, ↑/↓ fan power, q quit, / command:
        /theme, /layout, /delay, /vim, /reset, /help

      TEXT

    record Options, demo : Bool = false, exit_code : Int32? = nil, socket : String? = nil,
      state : String? = nil, command : String? = nil, read_only : Bool = false

    def run(args : Array(String)) : Int32
      options = parse(args)
      if code = options.exit_code
        return code
      end

      case command = options.command
      when nil         then editor(options.demo)
      when "start"     then control(:start)
      when "stop"      then control(:stop)
      when "status"    then control(:status)
      when "install"   then Daemon::Installer.install
      when "uninstall" then Daemon::Installer.uninstall
      when "daemon"    then daemon(options)
      else
        STDERR.puts "fangui: unknown command '#{command}'\n\n#{USAGE}"
        2
      end
    end

    def parse(args : Array(String)) : Options
      demo = false
      exit_code : Int32? = nil
      socket : String? = nil
      state : String? = nil
      command : String? = nil
      read_only = false

      parser = OptionParser.new do |opts|
        opts.banner = USAGE
        opts.on("--demo", "Simulated fan and sensors") { demo = true }
        opts.on("--socket PATH", "daemon: socket to listen on (development)") { |path| socket = path }
        opts.on("--state PATH", "daemon: state file (development)") { |path| state = path }
        opts.on("--read-only", "daemon: real sensors, never write (benchmarks)") { read_only = true }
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
        opts.unknown_args { |rest, _| command = rest.first? }
      end
      parser.parse(args)
      Options.new(demo, exit_code, socket, state, command, read_only)
    end

    # The editor talks to the daemon when there is one; otherwise it drives
    # the fans itself (root) or just shows what it would do.
    private def editor(demo : Bool) : Int32
      unless STDIN.tty? && STDOUT.tty?
        STDERR.puts "fangui: the editor needs an interactive terminal"
        return 1
      end

      chip = demo ? "Apple M-series (demo)" : Hardware.chip_name
      unless demo || Hardware.apple_silicon?(chip)
        STDERR.puts "fangui: only Apple Silicon (M-series) Macs are supported (found: #{chip})"
        return 1
      end

      config = Config.load
      session = demo ? local_session(SMC::FakeBackend.new, chip, config, can_write: true) : connect(chip, config)
      curve = Curve.new(session.status.curve)
      config.curve = curve.levels.dup
      config.delay_up = session.status.delay_up
      config.delay_down = session.status.delay_down

      app = UI::App.new(config, curve, session, chip, demo)
      UI::Runner.new(app, session).run
      0
    rescue ex : SMC::Error | Daemon::Error
      STDERR.puts "fangui: #{ex.message}"
      1
    end

    private def connect(chip : String, config : Config) : UI::Session
      client = Daemon::Client.new
      # Opening the editor turns the curve on; closing it leaves it on.
      UI::RemoteSession.new(client, client.start)
    rescue Daemon::Unreachable
      notice = if Privileges.root?
                 "no daemon: the curve stops when you quit — sudo fangui install keeps it running"
               else
                 "monitor only: sudo fangui install (once) lets fangui control the fan"
               end
      local_session(SMC::IOKitBackend.new, chip, config, Privileges.root?, notice)
    end

    private def local_session(backend : SMC::Backend, chip : String, config : Config,
                              can_write : Bool, notice : String? = nil) : UI::Session
      hardware = Hardware.new(backend, chip)
      controller = Controller.new(hardware, Curve.new(config.curve), can_write)
      controller.set_delays(config.delay_up, config.delay_down)
      controller.tick # first reading before the first frame
      UI::LocalSession.new(controller, hardware, notice)
    end

    private def control(action : Symbol) : Int32
      client = Daemon::Client.new
      status = case action
               when :start then client.start
               when :stop  then client.stop
               else             client.status
               end
      puts describe(status, action)
      0
    rescue ex : Daemon::Unreachable
      action == :stop && Privileges.root? ? force_stop : not_running(ex)
    rescue ex : Daemon::Error
      STDERR.puts "fangui: #{ex.message}"
      1
    end

    def describe(status : Status, action : Symbol) : String
      case action
      when :stop  then "fangui: fans handed back to macOS (`fangui start` or `fangui` turns the curve on)"
      when :start then "fangui: curve on"
      else             status_report(status)
      end
    end

    private def status_report(status : Status) : String
      String.build do |io|
        io << "fangui: daemon " << status.version << ", curve " << (status.active? ? "on" : "stopped")
        io << "\n  state        " << status.state.to_s.downcase
        status.effective_temperature.try { |temp| io << "\n  temperature  " << temp.round(1) << "°C" }
        status.active_column.try do |column|
          io << "\n  column       " << Curve.label(column) << " → " << Curve.level_label(status.level)
          status.pending_in.try do |wait|
            coming = status.pending_column.try { |index| status.curve[index]? }
            io << " (" << Curve.level_label(coming) << " in " << wait.ceil.to_i << "s)" if coming != status.level
          end
        end
        io << "\n  delay        heating " << status.delay_up << "s, cooling " << status.delay_down << "s"
        status.fans.each do |fan|
          io << "\n  fan " << fan.index << "        " << fan.actual.round.to_i << " RPM (" << fan.mode.to_s.downcase
          status.targets[fan.index]?.try { |target| io << ", target " << target.round.to_i }
          io << ")"
        end
        status.error.try { |error| io << "\n  error        " << error }
        if status.version != VERSION
          io << "\n  update       the daemon is " << status.version << ", this is " << VERSION
          io << ": sudo fangui install"
        end
      end
    end

    # No daemon, but root: put every fan back under macOS control directly.
    private def force_stop : Int32
      hardware = Hardware.new(SMC::IOKitBackend.new)
      hardware.fan_count.times { |index| hardware.restore(index) }
      puts "fangui: no daemon running; fans set back to macOS control"
      0
    rescue ex : SMC::Error
      STDERR.puts "fangui: #{ex.message}"
      1
    end

    private def not_running(ex : Exception) : Int32
      STDERR.puts "fangui: the daemon is not running (#{ex.message})"
      STDERR.puts "        install it once with: sudo fangui install"
      1
    end

    private def daemon(options : Options) : Int32
      unless options.demo || options.read_only || Privileges.root?
        STDERR.puts "fangui: the daemon runs as root under launchd — use: sudo fangui install"
        return 1
      end
      backend = options.demo ? SMC::FakeBackend.new : SMC::IOKitBackend.new
      store = options.state.try { |path| Daemon::StateStore.new(Path.new(path)) } || Daemon::StateStore.new
      Daemon::Server.new(Hardware.new(backend), store, options.socket || Daemon::SOCKET_PATH,
        can_write: !options.read_only).run
      0
    rescue ex : SMC::Error | Socket::Error
      STDERR.puts "fangui: #{ex.message}"
      1
    end
  end
end
