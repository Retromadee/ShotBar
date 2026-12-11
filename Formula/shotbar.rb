class Shotbar < Formula
  desc "Take screenshots from the macOS menu bar"
  homepage "https://github.com/Retromadee/ShotBar"
  url "https://github.com/Retromadee/ShotBar/archive/refs/tags/v1.1.0.tar.gz"
  sha256 "4cabe1f6fba80391424edd4df056b70f21f9fddbb5495181a21884c148794dce"
  license "MIT"

  depends_on macos: :ventura

  def install
    system "swiftc", "-O", "Sources/ShotBar/main.swift", "-o", "shotbar"
    bin.install "shotbar"
  end

  service do
    run opt_bin/"shotbar"
    keep_alive successful_exit: false
    process_type :interactive
  end

  def caveats
    <<~EOS
      Start ShotBar now and at every login:
        brew services start retromadee/shotbar/shotbar
      macOS asks for Screen Recording permission the first time you take a screenshot.
    EOS
  end

  test do
    assert_predicate bin/"shotbar", :executable?
  end
end
