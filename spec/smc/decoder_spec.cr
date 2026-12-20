require "../spec_helper"

describe Fantui::SMC::Decoder do
  it "decodes little-endian floats (flt)" do
    Fantui::SMC::Decoder.decode("flt ", Bytes[0x00, 0x00, 0x7a, 0x44]).should eq(1000.0)
  end

  it "decodes signed fixed point (sp78)" do
    Fantui::SMC::Decoder.decode("sp78", Bytes[0x2d, 0x80]).should eq(45.5)
    Fantui::SMC::Decoder.decode("sp78", Bytes[0xff, 0x00]).should eq(-1.0)
  end

  it "decodes fpe2 and unsigned integers" do
    Fantui::SMC::Decoder.decode("fpe2", Bytes[0x1f, 0x40]).should eq(2000.0)
    Fantui::SMC::Decoder.decode("ui8 ", Bytes[3]).should eq(3.0)
    Fantui::SMC::Decoder.decode("ui16", Bytes[0x01, 0x00]).should eq(256.0)
    Fantui::SMC::Decoder.decode("ui32", Bytes[0, 0, 0x05, 0x59]).should eq(1369.0)
  end

  it "round-trips the types fantui writes" do
    {"flt " => 2345.0, "ui8 " => 1.0, "ui16" => 512.0, "ui32" => 70_000.0}.each do |type, value|
      bytes = Fantui::SMC::Decoder.encode(type, value)
      Fantui::SMC::Decoder.decode(type, bytes).should eq(value)
    end
  end

  it "rejects short buffers and unknown types" do
    expect_raises(Fantui::SMC::Error) { Fantui::SMC::Decoder.decode("flt ", Bytes[0, 0]) }
    expect_raises(Fantui::SMC::Error) { Fantui::SMC::Decoder.decode("ch8*", Bytes[0]) }
    expect_raises(Fantui::SMC::Error) { Fantui::SMC::Decoder.encode("sp78", 1.0) }
  end

  it "packs and unpacks four-char codes" do
    code = Fantui::SMC::Decoder.fourcc("F0Md")
    code.should eq(0x46304d64_u32)
    Fantui::SMC::Decoder.from_fourcc(code).should eq("F0Md")
    Fantui::SMC::Decoder.fourcc("ui8").should eq(Fantui::SMC::Decoder.fourcc("ui8 "))
  end
end
