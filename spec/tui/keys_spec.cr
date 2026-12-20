require "../spec_helper"

private def codes(input : String)
  FanGui::TUI::Keys.parse(input).map(&.code)
end

describe FanGui::TUI::Keys do
  it "parses arrow keys in both CSI and SS3 forms" do
    codes("\e[A\e[B\e[C\e[D").should eq([FanGui::TUI::KeyCode::Up, FanGui::TUI::KeyCode::Down,
                                         FanGui::TUI::KeyCode::Right, FanGui::TUI::KeyCode::Left])
    codes("\eOA\eOD").should eq([FanGui::TUI::KeyCode::Up, FanGui::TUI::KeyCode::Left])
  end

  it "ignores modifiers on arrows" do
    codes("\e[1;5C").should eq([FanGui::TUI::KeyCode::Right])
  end

  it "parses Home/End variants" do
    codes("\e[H\e[F\e[1~\e[4~").should eq([FanGui::TUI::KeyCode::Home, FanGui::TUI::KeyCode::End,
                                           FanGui::TUI::KeyCode::Home, FanGui::TUI::KeyCode::End])
  end

  it "treats a lone ESC as Escape" do
    codes("\e").should eq([FanGui::TUI::KeyCode::Escape])
  end

  it "parses characters and control keys" do
    keys = FanGui::TUI::Keys.parse("/vim\r\u007f\u0003")
    keys.map(&.char).first(4).should eq(['/', 'v', 'i', 'm'])
    keys.last(3).map(&.code).should eq([FanGui::TUI::KeyCode::Enter, FanGui::TUI::KeyCode::Backspace,
                                        FanGui::TUI::KeyCode::CtrlC])
  end
end
