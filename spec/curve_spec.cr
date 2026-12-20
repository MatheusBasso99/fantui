require "./spec_helper"

describe Fantui::Curve do
  it "has the full scale: Auto + 10..100% and <30°C .. 100°C<" do
    Fantui::Curve::LEVELS.should eq([nil, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100])
    labels = (0...Fantui::Curve::COLUMNS).map { |column| Fantui::Curve.label(column) }
    labels.should eq(["<30°C", "40°C", "50°C", "60°C", "70°C", "80°C", "90°C", "100°C", "100°C<"])
  end

  it "maps a temperature to its column (N°C covers N-10 < t <= N)" do
    Fantui::Curve.column_of(20.0).should eq(0)
    Fantui::Curve.column_of(30.0).should eq(0)
    Fantui::Curve.column_of(30.1).should eq(1)
    Fantui::Curve.column_of(39.2).should eq(1)
    Fantui::Curve.column_of(40.0).should eq(1)
    Fantui::Curve.column_of(99.9).should eq(7)
    Fantui::Curve.column_of(100.5).should eq(8)
  end

  it "moves levels one step at a time within Auto..100%" do
    curve = Fantui::Curve.new([nil] * Fantui::Curve::COLUMNS)
    curve.lower_level(0).should be_false
    curve.raise_level(0).should be_true
    curve[0].should eq(10)
    10.times { curve.raise_level(0) }
    curve[0].should eq(100)
    curve.raise_level(0).should be_false
    curve.lower_level(0)
    curve[0].should eq(90)
  end

  it "turns a level into RPM across the fan's range" do
    Fantui::Curve.rpm_for(0, 1000.0, 4900.0).should eq(1000.0)
    Fantui::Curve.rpm_for(30, 1000.0, 4900.0).should eq(2170.0)
    Fantui::Curve.rpm_for(100, 1000.0, 4900.0).should eq(4900.0)
  end

  it "validates saved curves" do
    Fantui::Curve.valid?(Fantui::Curve::DEFAULT).should be_true
    Fantui::Curve.valid?([nil, 15] + [nil] * 7).should be_false
    Fantui::Curve.valid?([nil] * 3).should be_false
    expect_raises(ArgumentError) { Fantui::Curve.new([nil] * 3) }
  end

  it "resets to the default curve" do
    curve = Fantui::Curve.new([100] * Fantui::Curve::COLUMNS)
    curve.reset
    curve.levels.should eq(Fantui::Curve::DEFAULT)
  end
end
