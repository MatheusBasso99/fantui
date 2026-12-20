require "file_utils"

module Fantui
  module Daemon
    # `sudo fantui install` / `sudo fantui uninstall`: the same for a Homebrew
    # install and a build from source.
    #
    # The daemon binary is copied to a root-owned folder: launchd must never
    # run, as root, a file the user (or any program of theirs) can replace,
    # such as ~/.local/bin/fantui or Homebrew's /opt/homebrew/bin/fantui.
    module Installer
      extend self

      LABEL  = "fantui.daemon"
      HELPER = "/Library/PrivilegedHelperTools/fantui"
      PLIST  = "/Library/LaunchDaemons/#{LABEL}.plist"
      LOG    = "/var/log/fantui.log"

      # Tools run by full path: `sudo` keeps the user's PATH, whose first
      # folders (~/.local/bin, /opt/homebrew/bin) the user can write to, so a
      # tool looked up by name could be someone else's program, run as root.
      OTOOL     = "/usr/bin/otool"
      LAUNCHCTL = "/bin/launchctl"

      def install(io : IO = STDOUT) : Int32
        return needs_root(io, "install") unless Privileges.root?
        source = Process.executable_path || return fail(io, "cannot find the fantui executable")

        foreign = foreign_libraries(otool(source))
        unless foreign.empty?
          return fail(io, "this build loads #{foreign.join(", ")}; a root daemon must not load " \
                          "libraries from a user-writable folder. Rebuild with `make` or Homebrew.")
        end

        launchctl("bootout", "system/#{LABEL}")
        copy_helper(source)
        seed_state(io)
        File.write(PLIST, plist, perm: 0o644)
        File.chown(PLIST, 0, 0)
        return fail(io, "launchctl could not start #{PLIST} (see #{LOG})") unless bootstrap

        if wait_for_daemon
          io.puts "fantui: daemon installed — it starts with the Mac and keeps the curve running."
          io.puts "        `fantui` opens the editor (no sudo), `fantui stop` hands the fans back to macOS."
          0
        else
          fail(io, "the daemon did not answer; see #{LOG}")
        end
      rescue ex : File::Error | IO::Error
        fail(io, ex.message || "install failed")
      end

      def uninstall(io : IO = STDOUT) : Int32
        return needs_root(io, "uninstall") unless Privileges.root?
        # launchd sends SIGTERM: the daemon hands the fans back before exiting.
        launchctl("bootout", "system/#{LABEL}")
        [PLIST, HELPER, SOCKET_PATH, LOG].each { |path| File.delete?(path) }
        FileUtils.rm_rf(StateStore::DEFAULT_PATH.parent)
        io.puts "fantui: daemon removed — the fans are back under macOS control."
        0
      rescue ex : File::Error
        fail(io, ex.message || "uninstall failed")
      end

      def plist : String
        <<-XML
          <?xml version="1.0" encoding="UTF-8"?>
          <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
          <plist version="1.0">
          <dict>
            <key>Label</key>
            <string>#{LABEL}</string>
            <key>ProgramArguments</key>
            <array>
              <string>#{HELPER}</string>
              <string>daemon</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
            <key>KeepAlive</key>
            <true/>
            <key>StandardOutPath</key>
            <string>#{LOG}</string>
            <key>StandardErrorPath</key>
            <string>#{LOG}</string>
          </dict>
          </plist>

          XML
      end

      # Libraries from `otool -L` output that are not part of macOS itself.
      def foreign_libraries(otool_output : String) : Array(String)
        otool_output.lines.skip(1).compact_map do |line|
          library = line.strip.split(" (").first
          library unless library.empty? || library.starts_with?("/usr/lib/") || library.starts_with?("/System/")
        end
      end

      # `otool -L` output for *path*: the libraries it loads.
      def otool(path : String) : String
        output = IO::Memory.new
        Process.run(OTOOL, ["-L", path], output: output, error: Process::Redirect::Close)
        output.to_s
      rescue IO::Error | File::Error
        "" # no otool: nothing to check against
      end

      private def copy_helper(source : String) : Nil
        return if same_file?(source, HELPER) # reinstalling from the helper itself
        Dir.mkdir_p(File.dirname(HELPER), 0o755)
        temp = "#{HELPER}.new"
        File.copy(source, temp)
        File.chown(temp, 0, 0)
        File.chmod(temp, 0o755)
        File.rename(temp, HELPER)
      end

      private def same_file?(a : String, b : String) : Bool
        File.realpath(a) == File.realpath(b)
      rescue File::Error
        false
      end

      # First install: start from the curve the user already edited.
      private def seed_state(io : IO) : Nil
        store = StateStore.new
        return if File.exists?(store.path)
        config = Config.load
        store.save(StateStore::State.new(active: true, curve: config.curve))
        io.puts "fantui: using the curve from #{config.path}"
      end

      private def bootstrap : Bool
        5.times do
          return true if launchctl("bootstrap", "system", PLIST)
          sleep 500.milliseconds # launchd may still be tearing down the old job
        end
        false
      end

      private def wait_for_daemon : Bool
        client = Client.new(SOCKET_PATH, timeout: 1.second)
        20.times do
          return true if client.reachable?
          sleep 250.milliseconds
        end
        false
      end

      def launchctl(*args : String) : Bool
        Process.run(LAUNCHCTL, args.to_a, output: Process::Redirect::Close, error: Process::Redirect::Close).success?
      end

      private def needs_root(io : IO, command : String) : Int32
        fail(io, "needs root: sudo fantui #{command}")
      end

      private def fail(io : IO, message : String) : Int32
        io.puts "fantui: #{message}"
        1
      end
    end
  end
end
