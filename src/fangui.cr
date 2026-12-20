# fangui — a terminal fan-curve controller for Apple Silicon Macs.
#
# The SMC access, fan unlock/restore sequence, data decoding and the
# look of the UI are ported from CurveFan
# (https://github.com/BeastOrange/CurveFan, MIT).
module Fangui
  VERSION = "0.3.0"
end

require "./fangui/privileges"
require "./fangui/smc/backend"
require "./fangui/smc/decoder"
require "./fangui/smc/iokit_backend"
require "./fangui/smc/fake_backend"
require "./fangui/hardware"
require "./fangui/curve"
require "./fangui/config"
require "./fangui/controller"
require "./fangui/daemon/protocol"
require "./fangui/daemon/state_store"
require "./fangui/daemon/server"
require "./fangui/daemon/installer"
require "./fangui/tui/style"
require "./fangui/tui/themes"
require "./fangui/tui/canvas"
require "./fangui/tui/keys"
require "./fangui/tui/terminal"
require "./fangui/ui/layout"
require "./fangui/ui/picker"
require "./fangui/ui/chart_view"
require "./fangui/ui/screen"
require "./fangui/ui/session"
require "./fangui/ui/app"
require "./fangui/ui/runner"
require "./fangui/cli"
