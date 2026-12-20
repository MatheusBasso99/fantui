require "./spec_helper"

describe FanGui::Curve do
  it "has the full scale: Auto + 10..100% and <30°C .. 100°C<" do
    FanGui::Curve::LEVELS.should eq([nil, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100])
    labels = (0...FanGui::Curve::COLUMNS).map { |column| FanGui::Curve.label(column) }
    labels.should eq(["<30°C", "40°C", "50°C", "60°C", "70°C", "80°C", "90°C", "100°C", "100°C<"])
  end

  it "maps a temperature to its column (N°C covers N-10 < t <= N)" do
    curve = FanGui::Curve.new
    curve.column_for(20.0).should eq(0)
    curve.column_for(30.0).should eq(0)
    curve.column_for(30.1).should eq(1)
    curve.column_for(40.0).should eq(1)
    curve.column_for(99.9).should eq(7)
    curve.column_for(100.5).should eq(8)
  end

  it "steps up at once but only steps down past the hysteresis" do
    curve = FanGui::Curve.new
    # the 70°C column covers 60-70°C: leaving it downwards needs < 58°C
    curve.column_for(59.0, current: 4).should eq(4)
    curve.column_for(57.9, current: 4).should eq(3)
    curve.column_for(45.0, current: 4).should eq(2)
    curve.column_for(71.0, current: 4).should eq(5)
  end

  it "says until when hysteresis holds a column" do
    FanGui::Curve.held_until(2, 39.5).should eq(38.0) # 50°C column, already below 40°C
    FanGui::Curve.held_until(2, 38.0).should be_nil   # steps down at 38°C
    FanGui::Curve.held_until(2, 45.0).should be_nil   # really in the 50°C column
    FanGui::Curve.held_until(0, 10.0).should be_nil
  end

  it "moves levels one step at a time within Auto..100%" do
    curve = FanGui::Curve.new([nil] * FanGui::Curve::COLUMNS)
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
    FanGui::Curve.rpm_for(0, 1000.0, 4900.0).should eq(1000.0)
    FanGui::Curve.rpm_for(30, 1000.0, 4900.0).should eq(2170.0)
    FanGui::Curve.rpm_for(100, 1000.0, 4900.0).should eq(4900.0)
  end

  it "validates saved curves" do
    FanGui::Curve.valid?(FanGui::Curve::DEFAULT).should be_true
    FanGui::Curve.valid?([nil, 15] + [nil] * 7).should be_false
    FanGui::Curve.valid?([nil] * 3).should be_false
    expect_raises(ArgumentError) { FanGui::Curve.new([nil] * 3) }
  end

  it "resets to the default curve" do
    curve = FanGui::Curve.new([100] * FanGui::Curve::COLUMNS)
    curve.reset
    curve.levels.should eq(FanGui::Curve::DEFAULT)
  end
end
