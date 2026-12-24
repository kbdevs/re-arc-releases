# ReArcReal Releases

Public release channel for **ReArcReal** — a native macOS (Apple Silicon) reconstruction of Arc Browser (`1.171.0`, build `89666`) powered by **Chromium 156** (CEF).

## Install (recommended — zero Gatekeeper prompt)

```sh
curl -fsSL https://raw.githubusercontent.com/kbdevs/re-arc-releases/main/install.sh | sh
```

**What this does:**
- Fetches [`latest.json`](https://github.com/kbdevs/re-arc-releases/releases/latest/download/latest.json) over HTTPS (TLS 1.2+)
- Downloads `ReArcReal.dmg` and verifies its **SHA-256** checksum
- Mounts read-only and verifies `CFBundleIdentifier` (`dev.kbdevs.rearc.real`), anti-downgrade build number, and `codesign --verify --deep --strict`
- Installs `ReArcReal.app` atomically to `/Applications` (or `~/Applications` if `/Applications` isn't writable), clears any quarantine attribute, and launches the app
- Requires no Apple Developer notarization and no Xcode Command Line Tools

## Auto-Updates

- Starting with **build 97**, **ReArcReal** checks this repository's [`latest.json`](https://github.com/kbdevs/re-arc-releases/releases/latest/download/latest.json) feed automatically in the background (and on demand via **Arc → Check for Updates…**), verifies SHA-256 + bundle signature, swaps the app in place, and relaunches cleanly.
- If you installed **build 96** (initial release), re-run the 1-line command above once build 97 is published to pick up in-app auto-updates.

## Manual DMG Install

1. Download `ReArcReal.dmg` from the [Latest Release](https://github.com/kbdevs/re-arc-releases/releases/latest).
2. Open the DMG and drag **ReArcReal.app** into `/Applications`.
3. Because builds are ad-hoc signed rather than Apple Developer notarized, clear the browser quarantine attribute once in Terminal before opening:

```sh
xattr -cr /Applications/ReArcReal.app
```

## Requirements

- **macOS 14.0 (Sonoma)** or later
- **Apple Silicon (`arm64`)** Mac

## Release Feed

- Latest release page: [github.com/kbdevs/re-arc-releases/releases/latest](https://github.com/kbdevs/re-arc-releases/releases/latest)
- Machine-readable update manifest: [`latest.json`](https://github.com/kbdevs/re-arc-releases/releases/latest/download/latest.json)
