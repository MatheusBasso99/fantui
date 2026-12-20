require "../spec_helper"

private def theme(name : String) : Fantui::TUI::Palette
  Fantui::TUI::Themes.find(name) || raise "no theme #{name}"
end

private def hex(value : Int32) : Fantui::TUI::RGB
  Fantui::TUI::RGB.hex(value)
end

describe Fantui::TUI::Themes do
  it "offers the classic look first, then the whole catalog, each with its own id" do
    themes = Fantui::TUI::Themes.all
    themes.first.should eq(Fantui::TUI::Theme::DEFAULT)
    themes.size.should eq(103)
    themes.map(&.id).uniq!.size.should eq(themes.size)
    themes.map(&.name).should contain("Warm Paper")
    themes.map(&.name).should contain("Endesga 32")
  end

  it "finds a theme by id, by name or by the only match" do
    Fantui::TUI::Themes.find("monokai").try(&.name).should eq("Monokai")
    Fantui::TUI::Themes.find("Solarized Dark").try(&.id).should eq("solarized_dark")
    Fantui::TUI::Themes.find("catpp").try(&.id).should eq("catppuccin_mocha")
    Fantui::TUI::Themes.find("solarized").should be_nil # two of them
    Fantui::TUI::Themes.find("no such theme").should be_nil
    Fantui::TUI::Themes.find("").should be_nil
  end

  it "takes the catalog's colors as they are" do
    monokai = theme("monokai")
    monokai.bg.should eq(hex(0x272822))
    monokai.panel.should eq(hex(0x1e1f1c))
    monokai.text.should eq(hex(0xf8f8f2))
    monokai.accent.should eq(hex(0xfd971f))
  end

  it "uses a palette's green, orange and red for cool, warm and hot" do
    monokai = theme("monokai")
    monokai.temperature(40.0).should eq(hex(0xa6e22e))
    monokai.temperature(65.0).should eq(hex(0xfd971f))
    monokai.temperature(90.0).should eq(hex(0xf92672))
    monokai.temperature(nil).should eq(monokai.dim)
  end

  it "builds a ramp of three different colors when a palette has no such hues" do
    %w[trash80 inversion bring_me_hope warm_paper deck_handheld].each do |id|
      theme = theme(id)
      [theme.ok, theme.warn, theme.hot].uniq.size.should eq(3)
    end
  end

  it "keeps every theme readable on its background" do
    Fantui::TUI::Themes.all.each do |theme|
      background = theme.bg || hex(0x101012)
      {theme.text, theme.accent, theme.ok, theme.warn, theme.hot, theme.special, theme.dim}.each do |color|
        (color.contrast(background) >= 2).should be_true, "#{theme.id}: #{color} on #{background}"
      end
      (theme.text.contrast(theme.panel) >= 3).should be_true, "#{theme.id}: text on its overlays"
      (theme.on(theme.accent).contrast(theme.accent) >= 2).should be_true, "#{theme.id}: text on a badge"
    end
  end
end

describe Fantui::TUI::RGB do
  it "mixes, and measures contrast and hue" do
    hex(0x000000).mix(hex(0xffffff), 0.5).should eq(hex(0x808080))
    hex(0x000000).contrast(hex(0xffffff)).should be_close(21.0, 0.01)
    hex(0x336699).contrast(hex(0x336699)).should eq(1.0)
    hex(0xff0000).hue.should eq(0.0)
    hex(0x00ff00).hue.should eq(120.0)
    hex(0xff00ff).hue.should eq(300.0)
    hex(0x808080).saturation.should eq(0.0)
  end
end
