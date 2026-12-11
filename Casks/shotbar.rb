cask "shotbar" do
  version "1.0.0"
  sha256 "414cd2c28cdb23e6c4268250c9b0d88b79a9009fe7d7ffc1ab52f0e3cad73f00"

  url "https://github.com/Retromadee/ShotBar/releases/download/v#{version}/ShotBar-#{version}.dmg"
  name "ShotBar"
  desc "Take screenshots from the macOS menu bar"
  homepage "https://github.com/Retromadee/ShotBar"

  depends_on macos: ">= :ventura"

  app "ShotBar.app"

  uninstall quit: "io.github.retromadee.shotbar"

  zap trash: "~/Library/Preferences/io.github.retromadee.shotbar.plist"

  caveats <<~EOS
    ShotBar is not notarized. If macOS blocks it on first open, go to
    System Settings › Privacy & Security and click "Open Anyway".
    It asks for Screen Recording permission the first time you take a screenshot.
  EOS
end
