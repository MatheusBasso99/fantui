# fangui — a terminal fan-curve controller for Apple Silicon Macs.
#
# The SMC access, fan unlock/restore sequence, data decoding and the
# look of the UI are ported from CurveFan
# (https://github.com/BeastOrange/CurveFan, MIT).
module FanGui
  VERSION = "0.2.0"
end

require "./fan_gui/privileges"
require "./fan_gui/smc/backend"
require "./fan_gui/smc/decoder"
require "./fan_gui/smc/iokit_backend"
require "./fan_gui/smc/fake_backend"
require "./fan_gui/hardware"
require "./fan_gui/curve"
require "./fan_gui/config"
require "./fan_gui/controller"
require "./fan_gui/daemon/protocol"
require "./fan_gui/daemon/state_store"
require "./fan_gui/daemon/server"
require "./fan_gui/daemon/installer"
require "./fan_gui/tui/style"
require "./fan_gui/tui/canvas"
require "./fan_gui/tui/keys"
require "./fan_gui/tui/terminal"
require "./fan_gui/ui/chart_view"
require "./fan_gui/ui/screen"
require "./fan_gui/ui/session"
require "./fan_gui/ui/app"
require "./fan_gui/ui/runner"
require "./fan_gui/cli"
