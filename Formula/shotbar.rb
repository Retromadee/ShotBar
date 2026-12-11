class Shotbar < Formula
  desc "Take screenshots from the macOS menu bar"
  homepage "https://github.com/Retromadee/ShotBar"
  url "https://github.com/Retromadee/ShotBar/archive/refs/tags/v1.0.0.tar.gz"
  sha256 "e07f4be57925a1656845c2d7411d9578c2bddc04a821b854c3ff7a5f2543a111"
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
