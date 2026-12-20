require "../spec_helper"

describe FanGui::SMC::Decoder do
  it "decodes little-endian floats (flt)" do
    FanGui::SMC::Decoder.decode("flt ", Bytes[0x00, 0x00, 0x7a, 0x44]).should eq(1000.0)
  end

  it "decodes signed fixed point (sp78)" do
    FanGui::SMC::Decoder.decode("sp78", Bytes[0x2d, 0x80]).should eq(45.5)
    FanGui::SMC::Decoder.decode("sp78", Bytes[0xff, 0x00]).should eq(-1.0)
  end

  it "decodes fpe2 and unsigned integers" do
    FanGui::SMC::Decoder.decode("fpe2", Bytes[0x1f, 0x40]).should eq(2000.0)
    FanGui::SMC::Decoder.decode("ui8 ", Bytes[3]).should eq(3.0)
    FanGui::SMC::Decoder.decode("ui16", Bytes[0x01, 0x00]).should eq(256.0)
    FanGui::SMC::Decoder.decode("ui32", Bytes[0, 0, 0x05, 0x59]).should eq(1369.0)
  end

  it "round-trips the types fangui writes" do
    {"flt " => 2345.0, "ui8 " => 1.0, "ui16" => 512.0, "ui32" => 70_000.0}.each do |type, value|
      bytes = FanGui::SMC::Decoder.encode(type, value)
      FanGui::SMC::Decoder.decode(type, bytes).should eq(value)
    end
  end

  it "rejects short buffers and unknown types" do
    expect_raises(FanGui::SMC::Error) { FanGui::SMC::Decoder.decode("flt ", Bytes[0, 0]) }
    expect_raises(FanGui::SMC::Error) { FanGui::SMC::Decoder.decode("ch8*", Bytes[0]) }
    expect_raises(FanGui::SMC::Error) { FanGui::SMC::Decoder.encode("sp78", 1.0) }
  end

  it "packs and unpacks four-char codes" do
    code = FanGui::SMC::Decoder.fourcc("F0Md")
    code.should eq(0x46304d64_u32)
    FanGui::SMC::Decoder.from_fourcc(code).should eq("F0Md")
    FanGui::SMC::Decoder.fourcc("ui8").should eq(FanGui::SMC::Decoder.fourcc("ui8 "))
  end
end
