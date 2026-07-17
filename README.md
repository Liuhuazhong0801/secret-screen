# Secret Screen

[中文说明](README.zh-CN.md)

Secret Screen is a native macOS visual privacy mask built with Swift and AppKit. It places click-through overlays over every display and can keep a configurable spotlight around the pointer, helping reduce accidental exposure of on-screen information.

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-black)
![Swift 6.1](https://img.shields.io/badge/Swift-6.1-orange)
![License MIT](https://img.shields.io/badge/License-MIT-blue)
[![CI](https://github.com/Liuhuazhong0801/secret-screen/actions/workflows/ci.yml/badge.svg)](https://github.com/Liuhuazhong0801/secret-screen/actions/workflows/ci.yml)

> Secret Screen is a visual aid, not a physical privacy filter. It does not prevent screenshots, screen recordings, remote-desktop capture, or external-camera photography.

## Features

- Native AppKit interface with Overview, Shortcuts, Settings, and About pages
- Solid black, dimmed, and frosted-glass mask styles
- Optional mouse spotlight with small, medium, and large sizes
- Configurable dimmed-mask transparency from 10% to 90%
- Multi-display support, including negative-coordinate display layouts
- Customizable global shortcuts for protection and spotlight toggles
- Menu bar controls and optional launch at login
- Light, dark, and system themes
- Chinese and English interfaces
- No screen recording, accessibility, or input-monitoring permission required
- No screen capture, OCR, analytics, or upload of screen content

Protection is off whenever the app starts. The main window opens automatically only on the first launch. Later manual launches and launch-at-login starts stay in the menu bar until the user chooses **Open Main Window**.

## Requirements

- macOS 13 Ventura or later
- Apple Silicon Mac for the prebuilt `v0.1.0` release

## Install

1. Download the latest Apple Silicon DMG from [GitHub Releases](../../releases/latest).
2. Open the DMG.
3. Drag **Secret Screen** to **Applications**.
4. Start Secret Screen from the Applications folder.

The current community build is ad-hoc signed and is not notarized with an Apple Developer ID. On first launch, macOS may block it. If you trust the downloaded artifact, try opening it once, then go to **System Settings → Privacy & Security → Open Anyway**. Do not disable Gatekeeper globally.

The SHA-256 checksum is published next to every DMG release asset.

## Default shortcuts

| Action | Shortcut |
| --- | --- |
| Toggle protection | `⌃⌥P` |
| Toggle mouse spotlight | `⌃⌥L` |

Both shortcuts can be changed from the Shortcuts page. Conflicts with macOS or other applications are reported without replacing the last working shortcut.

## Build from source

The project uses SwiftPM and AppKit with no third-party runtime dependencies. A full Xcode installation is not required; Swift 6.1 command-line tools are sufficient.

```bash
make test
make app
```

Build outputs:

- `dist/Secret Screen.app`
- `dist/Secret-Screen-v0.1.0-macOS-arm64.dmg` after `make dmg`

`make dmg` uses Finder to save the drag-to-Applications layout, so it must run in an interactive macOS session.

## Privacy model

Secret Screen creates transparent, click-through `NSPanel` overlays and draws the mask locally. It does not read pixels from the real display. Keyboard, pointer, scrolling, and application interaction continue to reach the underlying apps.

The in-app preview is a locally drawn static simulation and does not access real screen content.

## Project structure

```text
Sources/SecretScreen/        AppKit application and overlay UI
Sources/SecretScreenCore/    Settings, geometry, and presentation state
Sources/SecretScreenChecks/  Dependency-free regression checks
scripts/                     App and DMG packaging scripts
```

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Security issues should follow [SECURITY.md](SECURITY.md).

## License

Secret Screen is available under the [MIT License](LICENSE).
