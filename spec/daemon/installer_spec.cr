require "../spec_helper"

describe FanGui::Daemon::Installer do
  it "writes a launchd plist that keeps the daemon alive" do
    plist = FanGui::Daemon::Installer.plist
    plist.should contain("<string>fangui.daemon</string>")
    plist.should contain("<string>/Library/PrivilegedHelperTools/fangui</string>")
    plist.should contain("<string>daemon</string>")
    plist.should contain("<key>KeepAlive</key>\n  <true/>")
    plist.should contain("<string>/var/log/fangui.log</string>")
  end

  it "produces a plist that plutil accepts" do
    path = File.tempname("fangui", ".plist")
    File.write(path, FanGui::Daemon::Installer.plist)
    Process.run("plutil", ["-lint", "-s", path]).success?.should be_true
  ensure
    File.delete?(path) if path
  end

  it "refuses libraries from outside macOS (a root daemon must not load them)" do
    otool = <<-OTOOL
      /opt/homebrew/bin/fangui:
      \t/System/Library/Frameworks/IOKit.framework/Versions/A/IOKit (compatibility version 1.0.0)
      \t/opt/homebrew/opt/bdw-gc/lib/libgc.1.dylib (compatibility version 1.0.0)
      \t/usr/lib/libSystem.B.dylib (compatibility version 1.0.0)
      OTOOL
    FanGui::Daemon::Installer.foreign_libraries(otool).should eq(["/opt/homebrew/opt/bdw-gc/lib/libgc.1.dylib"])
  end
end
