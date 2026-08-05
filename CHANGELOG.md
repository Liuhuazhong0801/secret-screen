# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.0] - 2026-08-05

### Added

- Select which connected displays receive the privacy overlay from the Overview page
- Persist display selection by system display UUID and refresh the list after display changes or reconnects

## [1.0.4] - 2026-07-17

### Changed

- Host the signed Sparkle appcast on GitHub Pages and publish it automatically from GitHub Releases

### Fixed

- Keep the About page in the up-to-date state after dismissing Sparkle's no-update alert

## [1.0.3] - 2026-07-17

### Added

- Universal 2 release builds supporting both Intel and Apple Silicon Macs in one DMG

### Fixed

- Generate each Sparkle appcast from an isolated staging directory so stale release archives cannot leak into a new feed

## [1.0.2] - 2026-07-17

### Added

- Sparkle 2 automatic updates with EdDSA-signed archives and feeds
- Reproducible Sparkle appcast generation for GitHub Release assets

### Changed

- Simplify software-update messages by removing implementation-specific checksum wording from the interface
- Replace the manual drag-to-Applications update flow with install-and-relaunch

### Fixed

- Fail DMG packaging when Finder does not persist the drag-to-Applications layout

## [1.0.1] - 2026-07-17

### Changed

- Replace the original shield artwork with a new privacy-lens app icon

### Fixed

- Hide the Dock icon when the main window closes while keeping menu bar controls available

## [1.0.0] - 2026-07-17

### Added

- In-app GitHub Release update checks from the About page
- Architecture-aware DMG downloads with SHA-256 verification and an explicit drag-to-Applications installation flow

### Changed

- Established `1.0.0` as the stable version baseline for future releases

## [0.1.0] - 2026-07-17

### Added

- Native AppKit main window and menu bar controls
- Multi-display click-through privacy overlays
- Solid black, dimmed, and frosted-glass styles
- Configurable mouse spotlight size and dimmed transparency
- Customizable global keyboard shortcuts with conflict handling
- Light, dark, and system themes
- Chinese and English interfaces
- Native launch-at-login support with menu-bar-only startup
- First-launch-only main window presentation
- Apple Silicon DMG packaging with a drag-to-Applications layout
- Dependency-free regression checks for settings and geometry

### Privacy

- No screen recording, accessibility, or input-monitoring permissions
- No screen capture, OCR, analytics, or upload of screen content

[Unreleased]: https://github.com/Liuhuazhong0801/secret-screen/compare/v1.1.0...HEAD
[1.1.0]: https://github.com/Liuhuazhong0801/secret-screen/compare/v1.0.4...v1.1.0
[1.0.4]: https://github.com/Liuhuazhong0801/secret-screen/compare/v1.0.3...v1.0.4
[1.0.3]: https://github.com/Liuhuazhong0801/secret-screen/compare/v1.0.2...v1.0.3
[1.0.2]: https://github.com/Liuhuazhong0801/secret-screen/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/Liuhuazhong0801/secret-screen/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/Liuhuazhong0801/secret-screen/compare/v0.1.0...v1.0.0
[0.1.0]: https://github.com/Liuhuazhong0801/secret-screen/releases/tag/v0.1.0
