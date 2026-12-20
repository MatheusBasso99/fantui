# fantui — a terminal fan-curve controller for Apple Silicon Macs.
#
# The SMC access, fan unlock/restore sequence, data decoding and the
# look of the UI are ported from CurveFan
# (https://github.com/BeastOrange/CurveFan, MIT).
module Fantui
  VERSION = "0.3.0"
end

require "./fantui/privileges"
require "./fantui/smc/backend"
require "./fantui/smc/decoder"
require "./fantui/smc/iokit_backend"
require "./fantui/smc/fake_backend"
require "./fantui/hardware"
require "./fantui/curve"
require "./fantui/config"
require "./fantui/controller"
require "./fantui/daemon/protocol"
require "./fantui/daemon/state_store"
require "./fantui/daemon/server"
require "./fantui/daemon/installer"
require "./fantui/tui/style"
require "./fantui/tui/themes"
require "./fantui/tui/canvas"
require "./fantui/tui/keys"
require "./fantui/tui/terminal"
require "./fantui/ui/layout"
require "./fantui/ui/picker"
require "./fantui/ui/chart_view"
require "./fantui/ui/screen"
require "./fantui/ui/session"
require "./fantui/ui/app"
require "./fantui/ui/runner"
require "./fantui/cli"
