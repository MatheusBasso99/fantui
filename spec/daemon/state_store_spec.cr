require "../spec_helper"

private def with_store(&)
  dir = File.tempname("fangui-state")
  yield FanGui::Daemon::StateStore.new(Path.new(dir, "state.json")), dir
ensure
  FileUtils.rm_rf(dir) if dir
end

describe FanGui::Daemon::StateStore do
  it "starts with the curve on and the default levels" do
    with_store do |store|
      state = store.load
      state.active?.should be_true
      state.curve.should eq(FanGui::Curve::DEFAULT)
    end
  end

  it "saves and loads, readable by everyone but written by its owner only" do
    with_store do |store|
      curve = [30, nil, nil, 20, 40, 60, 80, 100, 100] of Int32?
      store.save(FanGui::Daemon::StateStore::State.new(false, curve))
      loaded = store.load
      loaded.active?.should be_false
      loaded.curve.should eq(curve)
      File.info(store.path).permissions.value.should eq(0o644)
    end
  end

  it "ignores a broken or invalid file" do
    with_store do |store, dir|
      Dir.mkdir_p(dir)
      File.write(store.path, "{not json")
      store.load.curve.should eq(FanGui::Curve::DEFAULT)
      File.write(store.path, %({"active":false,"curve":[1,2,3]}))
      store.load.curve.should eq(FanGui::Curve::DEFAULT)
    end
  end
end
