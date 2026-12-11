# ShotBar

Screenshots from your Mac's menu bar, so you don't have to press ⌘⌃⇧4.

- **Click** the viewfinder and drag a selection. The screenshot goes to your clipboard, exactly like ⌘⌃⇧4. Press Space while selecting to pick a window instead.
- **Right-click** for more:
  - Capture Selection, Window or Full Screen
  - Open the Screenshot toolbar (⌘⇧5)
  - **Save To:** Clipboard, or a folder (your system screenshot folder by default, or one you choose)
  - **Timer:** none, 5 or 10 seconds
  - Open at Login, Quit
- It's tiny: about 25 MB of memory and no CPU when idle. It uses Apple's own `screencapture` tool.

Made for **macOS 13 Ventura, 14 Sonoma and 15 Sequoia**, which have no screenshot button for the menu bar. Universal app for Apple Silicon and Intel.

> **On macOS 26 Tahoe** you may not need this. Apple added Screenshot controls to Control Center, and you can drag them to the menu bar (Control Center › Edit Controls). ShotBar still works there if you prefer its one-click clipboard capture.

## Install

### Download (DMG)

1. Download `ShotBar-x.y.z.dmg` from the [latest release](https://github.com/Retromadee/ShotBar/releases/latest).
2. Open it and drag **ShotBar** into **Applications**.
3. Open it from Applications. macOS will block it the first time, because the app isn't notarized by Apple (that needs a paid developer account). To allow it, open **System Settings › Privacy & Security**, scroll down, click **Open Anyway** next to "ShotBar", and confirm.

### Homebrew

```sh
brew tap retromadee/shotbar https://github.com/Retromadee/ShotBar
brew install --cask retromadee/shotbar/shotbar
```

Or build it from source on your own Mac (no Gatekeeper step needed):

```sh
brew tap retromadee/shotbar https://github.com/Retromadee/ShotBar
brew install --formula retromadee/shotbar/shotbar
brew services start retromadee/shotbar/shotbar   # start now and at every login
```

## Updates

ShotBar checks for a new version at launch and once a day. When one is out, it shows what's new and offers **Install and Relaunch**: it downloads the update, checks it's signed with the same certificate, swaps it in and reopens. You can also use **Check for Updates…** in the menu. The check only asks GitHub for the latest release number; nothing about you is sent. Installed from source with Homebrew? Run `brew upgrade shotbar`.

## Screen Recording permission

macOS requires Screen Recording permission for any app that takes screenshots. Without it, a capture only shows your desktop picture. The first time you take a screenshot, macOS asks for it. If you said no, open **System Settings › Privacy & Security › Screen & System Audio Recording**, turn on **ShotBar**, then quit and reopen ShotBar.

Because the app isn't notarized, macOS may ask again after you update ShotBar to a new version.

## Uninstall

Quit ShotBar from its menu, then move it to the Trash. Or run `brew uninstall --cask shotbar`. If you used the formula, run `brew services stop retromadee/shotbar/shotbar && brew uninstall --formula shotbar`.

## Build it yourself

Needs the Xcode Command Line Tools (`xcode-select --install`).

```sh
./scripts/build.sh          # build/ShotBar.app and build/ShotBar-<version>.dmg
```

## License

MIT
