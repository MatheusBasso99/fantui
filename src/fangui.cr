# Entry point of the `fangui` command.
require "./fan_gui"

exit FanGui::CLI.run(ARGV)
