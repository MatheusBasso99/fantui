# Homebrew formula for fantui. The published copy lives in the tap
# repository MatheusBasso99/homebrew-fantui, as Formula/fantui.rb; this file
# is its template. For each release:
#
#   1. Set the version in shard.yml and src/fantui.cr, commit, tag, push:
#        git tag -a vX.Y.Z -m "fantui X.Y.Z" && git push origin main vX.Y.Z
#   2. Point `url` at the new tag and fill in `sha256` with:
#        curl -sL https://github.com/MatheusBasso99/fantui/archive/refs/tags/vX.Y.Z.tar.gz | shasum -a 256
#   3. Copy the result to the tap as Formula/fantui.rb and push it.
#
# Users install it with:
#   brew install MatheusBasso99/fantui/fantui
#   sudo fantui install
class Fantui < Formula
  desc "Fan curve controller for Apple Silicon Macs, in the terminal"
  homepage "https://github.com/MatheusBasso99/fantui"
  url "https://github.com/MatheusBasso99/fantui/archive/refs/tags/v0.3.1.tar.gz"
  sha256 "c626efef744812fd92e05b93946c2abae00c1f72f5c64ff76d513159e808ccf1"
  license "MIT"
  head "https://github.com/MatheusBasso99/fantui.git", branch: "main"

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
    bin.install "bin/fantui"
  end

  def caveats
    <<~EOS
      To keep your fan curve running after you close fantui, install the
      background daemon once (this is the only step that needs sudo):
        sudo fantui install

      After `brew upgrade fantui`, run `sudo fantui install` again to update it.
      Before `brew uninstall fantui`, remove it and give the fans back to macOS:
        sudo fantui uninstall
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/fantui --version")
    # The root daemon may load only libraries that ship with macOS, the same
    # check `fantui install` makes. otool's first line is the binary itself.
    libraries = shell_output("otool -L #{bin}/fantui").lines.drop(1).map { |line| line.strip.split(" (").first }
    assert libraries.all? { |lib| lib.start_with?("/usr/lib/", "/System/") }, libraries.join("\n")
    assert_match "needs root", shell_output("#{bin}/fantui install 2>&1", 1)
  end
end
