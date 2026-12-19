# bitos-clean — Homebrew formula (for the bitos-space/homebrew-tap repository)
#
# Install:  brew install bitos-space/tap/bitos-clean
#
# This copy lives in the main repo for reference. The Release workflow
# (scripts/bump-tap.sh) regenerates the live formula in the tap on every
# `v*.*.*` tag, filling in url + sha256. If you are creating the tap by
# hand: copy this file to <tap>/Formula/bitos-clean.rb and replace the
# URL and SHA256 below with values from the release you target
# (`shasum -a 256 <tarball>` on macOS, `sha256sum <tarball>` on Linux).

class BitosClean < Formula
  desc "Smart cleaning & maintenance suite for your terminal"
  homepage "https://bitos.space"
  url "https://github.com/bitos-space/bitos-clean/releases/download/v3.0.0/bitos-clean-v3.0.0.tar.gz"
  # ← replace with the real sha256 of the tarball:
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"
  license "MIT"

  def install
    # bin/bitos-clean resolves its sources relative to itself, so install
    # the whole tree into libexec and wrap the entry point.
    libexec.install Dir["bin/*"], "src"
    (bin/"bitos-clean").write_env_script libexec/"bitos-clean", HOME: ENV["HOME"]
  end

  test do
    assert_match "v#{version}", shell_output("#{bin}/bitos-clean --version")
  end
end
