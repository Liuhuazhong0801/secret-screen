#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Secret Screen"
EXECUTABLE_NAME="SecretScreen"
CONFIGURATION="release"
VERSION="$(/bin/cat "$ROOT_DIR/VERSION")"
BUILD_NUMBER="$(/bin/cat "$ROOT_DIR/BUILD_NUMBER")"
APP_DIR="$ROOT_DIR/dist/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
PLIST_PATH="$CONTENTS_DIR/Info.plist"

cd "$ROOT_DIR"

"$ROOT_DIR/scripts/swiftpm.sh" build --configuration "$CONFIGURATION" --product "$EXECUTABLE_NAME"
BIN_DIR="$("$ROOT_DIR/scripts/swiftpm.sh" build --configuration "$CONFIGURATION" --show-bin-path)"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
/usr/bin/install -m 755 "$BIN_DIR/$EXECUTABLE_NAME" "$MACOS_DIR/$EXECUTABLE_NAME"
/usr/bin/install -m 644 "$ROOT_DIR/Assets/Brand/app-icon-1024.png" "$RESOURCES_DIR/AppIcon.png"

"$BIN_DIR/$EXECUTABLE_NAME" --generate-app-icon "$RESOURCES_DIR/AppIcon.icns"

/usr/bin/plutil -create xml1 "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleDevelopmentRegion -string zh_CN "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleDisplayName -string "$APP_NAME" "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleExecutable -string "$EXECUTABLE_NAME" "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleIdentifier -string local.secretscreen "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleIconFile -string AppIcon "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleInfoDictionaryVersion -string 6.0 "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleName -string "$APP_NAME" "$PLIST_PATH"
/usr/bin/plutil -insert CFBundlePackageType -string APPL "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleShortVersionString -string "$VERSION" "$PLIST_PATH"
/usr/bin/plutil -insert CFBundleVersion -string "$BUILD_NUMBER" "$PLIST_PATH"
/usr/bin/plutil -insert LSMinimumSystemVersion -string 13.0 "$PLIST_PATH"
/usr/bin/plutil -insert NSHighResolutionCapable -bool true "$PLIST_PATH"
/usr/bin/plutil -insert NSPrincipalClass -string NSApplication "$PLIST_PATH"

/usr/bin/codesign --force --sign - --timestamp=none "$APP_DIR"

echo "Built: $APP_DIR"
