# ShotBar

Take a screenshot with one click in the menu bar, instead of pressing ⌘⌃⇧4.

## What it does

- **Click** the icon and drag over what you want. The screenshot goes straight to your clipboard, ready to paste.
- **Right-click** for more: capture a window or the whole screen, use a 5 or 10 second timer, or save to a folder instead of the clipboard.
- Tiny and quiet: it does nothing until you click it.

Made for macOS 13 Ventura, 14 Sonoma and 15 Sequoia, which have no screenshot button for the menu bar.

## Install

1. Download the **.dmg** file from the [latest release](https://github.com/Retromadee/ShotBar/releases/latest).
2. Open it and drag **ShotBar** into **Applications**.
3. Open it. The first time, macOS blocks it because it isn't from the App Store. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway**.

Or with Homebrew:

```sh
brew tap retromadee/shotbar https://github.com/Retromadee/ShotBar
brew install --cask retromadee/shotbar/shotbar
```

## How to use it

- **Click** the viewfinder icon and drag a box. Or press **Space** to pick a window instead.
- **Right-click** the icon for window, full screen, timer and **Save To**.
- To start it with your Mac, right-click and turn on **Open at Login**.

## Permission

The first time you take a screenshot, macOS asks to allow **Screen Recording**. Say yes, or your screenshots will only show your desktop picture. If you said no: **System Settings › Privacy & Security › Screen & System Audio Recording**, turn on **ShotBar**, then quit and reopen it.

## Updates

Updates come inside the app: when there's a new version, it asks and installs it for you.

## Uninstall

Right-click the icon › **Quit ShotBar**, then move **ShotBar** to the Trash.

---

Free and open source (MIT). Developers: see [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).
