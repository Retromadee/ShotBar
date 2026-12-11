cask "shotbar" do
  version "1.1.0"
  sha256 "adcfb53ffcb9b7685cd5336e4635ed9c57d03b468cdf6d85dcacc292a49b4cf5"

  url "https://github.com/Retromadee/ShotBar/releases/download/v#{version}/ShotBar-#{version}.dmg"
  name "ShotBar"
  desc "Take screenshots from the macOS menu bar"
  homepage "https://github.com/Retromadee/ShotBar"

  depends_on macos: ">= :ventura"

  auto_updates true

  app "ShotBar.app"

  uninstall quit: "io.github.retromadee.shotbar"

  zap trash: "~/Library/Preferences/io.github.retromadee.shotbar.plist"

  caveats <<~EOS
    ShotBar is not notarized. If macOS blocks it on first open, go to
    System Settings › Privacy & Security and click "Open Anyway".
    It asks for Screen Recording permission the first time you take a screenshot.
  EOS
end
