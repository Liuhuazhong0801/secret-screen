# Secret Screen

[中文说明](README.zh-CN.md)

Secret Screen is a native macOS visual privacy mask built with Swift and AppKit. It places click-through overlays over selected displays and can keep a configurable spotlight around the pointer, helping reduce accidental exposure of on-screen information.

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
- Multi-display support with per-display protection selection, including negative-coordinate layouts
- Customizable global shortcuts for protection and spotlight toggles
- Menu bar controls and optional launch at login
- Light, dark, and system themes
- Chinese and English interfaces
- One-click Sparkle updates from the About page, including automatic install and relaunch
- No screen recording, accessibility, or input-monitoring permission required
- No screen capture, OCR, analytics, or upload of screen content

Protection is off whenever the app starts. The main window opens automatically only on the first launch. Later manual launches and launch-at-login starts stay in the menu bar until the user chooses **Open Main Window**.

## Requirements

- macOS 13 Ventura or later
- Intel or Apple Silicon Mac for the Universal 2 release

## Install

1. Download the latest Universal DMG from [GitHub Releases](../../releases/latest).
2. Open the DMG.
3. Drag **Secret Screen** to **Applications**.
4. Start Secret Screen from the Applications folder.

## First-launch security warning

> [!WARNING]
> The current community build is ad-hoc signed and is not notarized with an Apple Developer ID. macOS cannot verify the developer's identity or use Apple's notarization service to check whether the downloaded app contains known malicious components. Do not bypass the warning if the DMG came from a third-party mirror or its checksum does not match the official Release asset.

Use this safer installation flow:

1. Download both the DMG and its `.sha256` file from the repository's official [GitHub Releases](../../releases/latest) page.
2. Put both files in the same directory and verify the DMG before opening it:

   ```bash
   shasum -a 256 -c Secret-Screen-v1.1.0-macOS-universal.dmg.sha256
   ```

3. Continue only if Terminal reports `OK`.
4. Open the DMG, drag Secret Screen to Applications, and try to launch it once.
5. If macOS reports that the developer cannot be verified or that Apple cannot check the app for malicious software, open **System Settings → Privacy & Security**, find the blocked Secret Screen message, and click **Open Anyway**.
6. Authenticate with your Mac password or Touch ID if requested, review the warning again, and click **Open** only if you trust the download.

Do not disable Gatekeeper globally and do not remove quarantine attributes with commands copied from untrusted websites. A future Developer ID-signed and notarized release will remove the need for this manual exception.

## Default shortcuts

| Action | Shortcut |
| --- | --- |
| Toggle protection | `⌃⌥P` |
| Toggle mouse spotlight | `⌃⌥L` |

Both shortcuts can be changed from the Shortcuts page. Conflicts with macOS or other applications are reported without replacing the last working shortcut.

## Build from source

The project uses SwiftPM and AppKit. Sparkle 2 provides the automatic update runtime; no full Xcode installation is required, and Swift 6.1 command-line tools are sufficient.

Release packaging cross-compiles the executable for `arm64` and `x86_64`, then combines both slices into one Universal 2 app.

`VERSION` is the source of truth for the public version and currently starts at `1.0.0`. Future releases should increment it using Semantic Versioning; `BUILD_NUMBER` must also increase for every distributed build.

```bash
make test
make app
make update-feed
```

Build outputs:

- `dist/Secret Screen.app`
- `dist/Secret-Screen-v1.1.0-macOS-universal.dmg` after `make dmg`
- `dist/appcast.xml` after `make update-feed`

`make dmg` uses Finder to save the drag-to-Applications layout, so it must run in an interactive macOS session.

`make update-feed` signs the DMG and appcast with the Sparkle EdDSA key stored in the current user's Keychain. Published GitHub Releases automatically generate and deploy the signed feed to `https://liuhuazhong0801.github.io/secret-screen/appcast.xml`.

See [the release guide](docs/RELEASING.md) for the bilingual, Chinese-first release-note convention and publication order.

## Privacy model

Secret Screen creates transparent, click-through `NSPanel` overlays and draws the mask locally. It does not read pixels from the real display. Keyboard, pointer, scrolling, and application interaction continue to reach the underlying apps.

The in-app preview is a locally drawn static simulation and does not access real screen content.

## Project structure

```text
Sources/SecretScreen/        AppKit application and overlay UI
Sources/SecretScreenCore/    Settings, geometry, and presentation state
Sources/SecretScreenChecks/  Dependency-free regression checks
Assets/Brand/                App icon source artwork
scripts/                     App and DMG packaging scripts
```

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Security issues should follow [SECURITY.md](SECURITY.md).

## License

Secret Screen is available under the [MIT License](LICENSE).
Sparkle and its bundled third-party notices are included under [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES/).
