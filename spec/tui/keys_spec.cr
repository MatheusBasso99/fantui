require "../spec_helper"

private def codes(input : String)
  Fangui::TUI::Keys.parse(input).map(&.code)
end

describe Fangui::TUI::Keys do
  it "parses arrow keys in both CSI and SS3 forms" do
    codes("\e[A\e[B\e[C\e[D").should eq([Fangui::TUI::KeyCode::Up, Fangui::TUI::KeyCode::Down,
                                         Fangui::TUI::KeyCode::Right, Fangui::TUI::KeyCode::Left])
    codes("\eOA\eOD").should eq([Fangui::TUI::KeyCode::Up, Fangui::TUI::KeyCode::Left])
  end

  it "ignores modifiers on arrows" do
    codes("\e[1;5C").should eq([Fangui::TUI::KeyCode::Right])
  end

  it "parses Home/End variants" do
    codes("\e[H\e[F\e[1~\e[4~").should eq([Fangui::TUI::KeyCode::Home, Fangui::TUI::KeyCode::End,
                                           Fangui::TUI::KeyCode::Home, Fangui::TUI::KeyCode::End])
  end

  it "parses Page Up / Page Down and Tab" do
    codes("\e[5~\e[6~\t").should eq([Fangui::TUI::KeyCode::PageUp, Fangui::TUI::KeyCode::PageDown,
                                     Fangui::TUI::KeyCode::Tab])
  end

  it "treats a lone ESC as Escape" do
    codes("\e").should eq([Fangui::TUI::KeyCode::Escape])
  end

  it "parses characters and control keys" do
    keys = Fangui::TUI::Keys.parse("/vim\r\u007f\u0003")
    keys.map(&.char).first(4).should eq(['/', 'v', 'i', 'm'])
    keys.last(3).map(&.code).should eq([Fangui::TUI::KeyCode::Enter, Fangui::TUI::KeyCode::Backspace,
                                        Fangui::TUI::KeyCode::CtrlC])
  end
end
