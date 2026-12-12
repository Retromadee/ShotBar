# Development

## Build

Needs the Xcode command line tools (`xcode-select --install`).

```sh
./scripts/build.sh          # build/ShotBar.app and build/ShotBar-<version>.dmg
```

Or build and run it from source with Homebrew (no Gatekeeper step, because it's compiled on your Mac):

```sh
brew tap retromadee/shotbar https://github.com/Retromadee/ShotBar
brew install --formula retromadee/shotbar/shotbar
brew services start retromadee/shotbar/shotbar   # start now and at every login
```

Remove it with `brew services stop retromadee/shotbar/shotbar && brew uninstall --formula shotbar`; update it with `brew upgrade shotbar`.

## How it works

ShotBar runs Apple's own `screencapture` tool. Releases are signed with a stable local certificate ("Snap Assist Local Signing") so the Screen Recording permission survives updates; the in-app updater refuses an update signed differently.

## Updates

At launch and once a day the app sends one HEAD request to `github.com/Retromadee/ShotBar/releases/latest` and reads the version from the redirect. Installing downloads `ShotBar-X.Y.Z.dmg` from the release (keep that file name), checks the bundle id, version and signing certificate, swaps the app and reopens it.
