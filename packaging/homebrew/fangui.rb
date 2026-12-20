# Homebrew formula for fangui. The published copy lives in the tap
# repository MatheusBasso99/homebrew-fangui, as Formula/fangui.rb; this file
# is its template. For each release:
#
#   1. Set the version in shard.yml and src/fangui.cr, commit, tag, push:
#        git tag v0.2.1 && git push origin main v0.2.1
#   2. Point `url` at the new tag and fill in `sha256` with:
#        curl -sL https://github.com/MatheusBasso99/fangui/archive/refs/tags/v0.2.1.tar.gz | shasum -a 256
#   3. Copy the result to the tap as Formula/fangui.rb and push it.
#
# Users install it with:
#   brew install MatheusBasso99/fangui/fangui
#   sudo fangui install
class Fangui < Formula
  desc "Fan curve controller for Apple Silicon Macs, in the terminal"
  homepage "https://github.com/MatheusBasso99/fangui"
  url "https://github.com/MatheusBasso99/fangui/archive/refs/tags/v0.2.1.tar.gz"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"
  license "MIT"
  head "https://github.com/MatheusBasso99/fangui.git", branch: "main"

  # libgc and pcre2 are linked statically (see the Makefile): the daemon runs
  # as root and must not load libraries from Homebrew's prefix at runtime.
  depends_on "bdw-gc" => :build
  depends_on "crystal" => :build
  depends_on "pcre2" => :build
  depends_on arch: :arm64
  depends_on :macos

  def install
    system "make", "build",
           "LIBGC_A=#{formula_opt_lib("bdw-gc")}/libgc.a",
           "LIBPCRE2_A=#{formula_opt_lib("pcre2")}/libpcre2-8.a"
    bin.install "bin/fangui"
  end

  def caveats
    <<~EOS
      To keep your fan curve running after you close fangui, install the
      background daemon once (this is the only step that needs sudo):
        sudo fangui install

      After `brew upgrade fangui`, run `sudo fangui install` again to update it.
      Before `brew uninstall fangui`, remove it and give the fans back to macOS:
        sudo fangui uninstall
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/fangui --version")
    # The root daemon may load only libraries that ship with macOS, the same
    # check `fangui install` makes. otool's first line is the binary itself.
    libraries = shell_output("otool -L #{bin}/fangui").lines.drop(1).map { |line| line.strip.split(" (").first }
    assert libraries.all? { |lib| lib.start_with?("/usr/lib/", "/System/") }, libraries.join("\n")
    assert_match "needs root", shell_output("#{bin}/fangui install 2>&1", 1)
  end
end
