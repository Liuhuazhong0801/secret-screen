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
FRAMEWORKS_DIR="$CONTENTS_DIR/Frameworks"
PLIST_PATH="$CONTENTS_DIR/Info.plist"
SPARKLE_FRAMEWORK_SOURCE="$ROOT_DIR/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"

cd "$ROOT_DIR"

"$ROOT_DIR/scripts/swiftpm.sh" build --configuration "$CONFIGURATION" --product "$EXECUTABLE_NAME"
BIN_DIR="$("$ROOT_DIR/scripts/swiftpm.sh" build --configuration "$CONFIGURATION" --show-bin-path)"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$FRAMEWORKS_DIR"
/usr/bin/install -m 755 "$BIN_DIR/$EXECUTABLE_NAME" "$MACOS_DIR/$EXECUTABLE_NAME"
/usr/bin/install -m 644 "$ROOT_DIR/Assets/Brand/app-icon-1024.png" "$RESOURCES_DIR/AppIcon.png"
if [[ ! -d "$SPARKLE_FRAMEWORK_SOURCE" ]]; then
    echo "Missing Sparkle framework: $SPARKLE_FRAMEWORK_SOURCE" >&2
    exit 1
fi
/usr/bin/ditto "$SPARKLE_FRAMEWORK_SOURCE" "$FRAMEWORKS_DIR/Sparkle.framework"
/usr/bin/install_name_tool \
    -add_rpath "@executable_path/../Frameworks" \
    "$MACOS_DIR/$EXECUTABLE_NAME"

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
/usr/bin/plutil -insert SUFeedURL -string "https://www.secret-screen.cn/appcast.xml" "$PLIST_PATH"
/usr/bin/plutil -insert SUPublicEDKey -string "UJSdTqSKl/+MYpPpHWB3w9yyN8SmWh8jmX6NCA3THWI=" "$PLIST_PATH"
/usr/bin/plutil -insert SUEnableAutomaticChecks -bool false "$PLIST_PATH"
/usr/bin/plutil -insert SUAllowsAutomaticUpdates -bool true "$PLIST_PATH"
/usr/bin/plutil -insert SUVerifyUpdateBeforeExtraction -bool true "$PLIST_PATH"
/usr/bin/plutil -insert SURequireSignedFeed -bool true "$PLIST_PATH"

/usr/bin/codesign --force --sign - --timestamp=none "$APP_DIR"

echo "Built: $APP_DIR"
