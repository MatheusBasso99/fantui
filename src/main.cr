# Entry point of the `fangui` command.
require "./fangui"

exit Fangui::CLI.run(ARGV)
