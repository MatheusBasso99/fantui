# Entry point of the `fantui` command.
require "./fantui"

exit Fantui::CLI.run(ARGV)
