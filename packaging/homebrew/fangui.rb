# Homebrew formula for fangui, for a tap of your own:
#
#   1. Create the GitHub repository OWNER/homebrew-fangui and put this file
#      in it as Formula/fangui.rb.
#   2. Tag a release of fangui (v0.2.1), then fill in `url` and `sha256`:
#        curl -sL https://github.com/OWNER/fangui/archive/refs/tags/v0.2.1.tar.gz | shasum -a 256
#   3. Users install it with:
#        brew install OWNER/fangui/fangui
#        sudo fangui install
class Fangui < Formula
  desc "Fan curve controller for Apple Silicon Macs, in the terminal"
  homepage "https://github.com/OWNER/fangui"
  url "https://github.com/OWNER/fangui/archive/refs/tags/v0.2.1.tar.gz"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"
  license "MIT"
  head "https://github.com/OWNER/fangui.git", branch: "main"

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
    # Nothing from Homebrew may be loaded by the root daemon.
    refute_match HOMEBREW_PREFIX.to_s, shell_output("otool -L #{bin}/fangui")
    assert_match "needs root", shell_output("#{bin}/fangui install 2>&1", 1)
  end
end
