# ReArcReal Releases

Public release channel for **ReArcReal** (macOS Apple Silicon, macOS 14+).

## Install (recommended — no Gatekeeper warning)

```sh
curl -fsSL https://raw.githubusercontent.com/kbdevs/re-arc-releases/main/install.sh | sh
```

This downloads the latest verified `ReArcReal.dmg`, checks its SHA-256 hash, installs `ReArcReal.app` to `/Applications` (or `~/Applications` if `/Applications` isn't writable), clears any quarantine flag, and launches the app.

Once installed, **ReArcReal** checks this repository for updates automatically (or anytime via **Arc → Check for Updates…**) and updates in place without re-running the installer.

## Manual DMG Install

Download `ReArcReal.dmg` from the [latest release](https://github.com/kbdevs/re-arc-releases/releases/latest), drag `ReArcReal.app` to `/Applications`, and run once in Terminal (because builds are ad-hoc signed rather than Apple Developer notarized):

```sh
xattr -cr /Applications/ReArcReal.app
```
