require "../spec_helper"

private def codes(input : String)
  Fantui::TUI::Keys.parse(input).map(&.code)
end

describe Fantui::TUI::Keys do
  it "parses arrow keys in both CSI and SS3 forms" do
    codes("\e[A\e[B\e[C\e[D").should eq([Fantui::TUI::KeyCode::Up, Fantui::TUI::KeyCode::Down,
                                         Fantui::TUI::KeyCode::Right, Fantui::TUI::KeyCode::Left])
    codes("\eOA\eOD").should eq([Fantui::TUI::KeyCode::Up, Fantui::TUI::KeyCode::Left])
  end

  it "ignores modifiers on arrows" do
    codes("\e[1;5C").should eq([Fantui::TUI::KeyCode::Right])
  end

  it "parses Home/End variants" do
    codes("\e[H\e[F\e[1~\e[4~").should eq([Fantui::TUI::KeyCode::Home, Fantui::TUI::KeyCode::End,
                                           Fantui::TUI::KeyCode::Home, Fantui::TUI::KeyCode::End])
  end

  it "parses Page Up / Page Down and Tab" do
    codes("\e[5~\e[6~\t").should eq([Fantui::TUI::KeyCode::PageUp, Fantui::TUI::KeyCode::PageDown,
                                     Fantui::TUI::KeyCode::Tab])
  end

  it "treats a lone ESC as Escape" do
    codes("\e").should eq([Fantui::TUI::KeyCode::Escape])
  end

  it "parses characters and control keys" do
    keys = Fantui::TUI::Keys.parse("/vim\r\u007f\u0003")
    keys.map(&.char).first(4).should eq(['/', 'v', 'i', 'm'])
    keys.last(3).map(&.code).should eq([Fantui::TUI::KeyCode::Enter, Fantui::TUI::KeyCode::Backspace,
                                        Fantui::TUI::KeyCode::CtrlC])
  end
end
