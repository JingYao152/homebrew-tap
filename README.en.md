# JingYao152 Homebrew Tap

[![Homebrew Tap CI](https://github.com/JingYao152/homebrew-tap/actions/workflows/ci.yml/badge.svg)](https://github.com/JingYao152/homebrew-tap/actions/workflows/ci.yml)
![macOS 15+](https://img.shields.io/badge/macOS-15%20Sequoia%2B-000000?logo=apple)
![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue)

[简体中文](README.md) | **English**

Official Homebrew Tap for [AuraCursor](https://github.com/JingYao152/AuraCursor) — a native macOS 15+ cursor studio with zero third-party dependencies, 100% offline operation, zero TCC privacy prompts, support for Windows `.cur` / `.ani` / `Install.inf` / `.zip`, macOS `.cape`, Linux Xcursor, PNG / GIF, and SVG vector cursors, plus live non-restart Simplified Chinese / English UI switching.

## Quick Install

```bash
# 1. Add the Tap
brew tap JingYao152/tap

# 2. Trust the third-party Tap (required once on Homebrew 6.0 / 7.0+ before loading custom Casks)
brew trust --tap JingYao152/tap

# 3. Install AuraCursor
brew install --cask JingYao152/tap/auracursor
```

### First-Launch Note for Unnotarized Public Beta Builds

Current Public Beta builds are signed with Ad-hoc + Hardened Runtime (not yet notarized with an Apple Developer ID certificate; note that modern Homebrew 5+/7+ removed legacy quarantine flags, so do not pass deprecated flags). If macOS Gatekeeper blocks the first launch, clear the quarantine attribute once in Terminal:

```bash
xattr -cr /Applications/AuraCursor.app
```

## Upgrade & Uninstall

```bash
# Upgrade to the latest release
brew update
brew upgrade --cask auracursor

# Uninstall the app (keeps your local cursor library and preferences)
brew uninstall --cask auracursor

# Completely uninstall and remove local library, caches, and preference files
brew uninstall --zap --cask auracursor
```

## Available Casks

| Cask | Current Version | System Requirement | Description |
| :--- | :--- | :--- | :--- |
| `auracursor` | `0.2,2` (`v0.2-b2`) | macOS 15.0 Sequoia+ | Offline native cursor studio for Windows, Cape, Xcursor, and SVG packs |

## Maintenance & Automated Sync

1. **Cross-Repository Auto-Bump (`repository_dispatch`)**: Whenever a new release is published in [`JingYao152/AuraCursor`](https://github.com/JingYao152/AuraCursor), its release pipeline dispatches an `auracursor-release` event to [`.github/workflows/bump-auracursor.yml`](.github/workflows/bump-auracursor.yml), which updates [`Casks/auracursor.rb`](Casks/auracursor.rb) and verifies `brew style` and `brew audit --cask --online` before committing to `main`.
2. **Deterministic Local Updater**: Maintainers can also update the Cask locally with [`scripts/update-cask.sh`](scripts/update-cask.sh):
   ```bash
   # Run round-trip & anti-injection self-tests
   ./scripts/update-cask.sh --self-test

   # Update version and SHA-256 (pass --notarized true once Apple notarization is enabled)
   ./scripts/update-cask.sh --version "0.2,2" --sha256 "<64-char-lowercase-sha256>" --notarized false
   ```

## License

Licensed under the [GNU General Public License v3.0](LICENSE).
