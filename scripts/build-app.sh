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

for arch in arm64 x86_64; do
    "$ROOT_DIR/scripts/swiftpm.sh" build \
        --configuration "$CONFIGURATION" \
        --product "$EXECUTABLE_NAME" \
        --arch "$arch"
done

ARM_BIN_DIR="$("$ROOT_DIR/scripts/swiftpm.sh" build --configuration "$CONFIGURATION" --arch arm64 --show-bin-path)"
INTEL_BIN_DIR="$("$ROOT_DIR/scripts/swiftpm.sh" build --configuration "$CONFIGURATION" --arch x86_64 --show-bin-path)"
ARM_BINARY="$ARM_BIN_DIR/$EXECUTABLE_NAME"
INTEL_BINARY="$INTEL_BIN_DIR/$EXECUTABLE_NAME"

if [[ ! -x "$ARM_BINARY" || ! -x "$INTEL_BINARY" ]]; then
    echo "Missing one or more architecture-specific executables." >&2
    exit 1
fi

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$FRAMEWORKS_DIR"
/usr/bin/lipo -create \
    "$ARM_BINARY" \
    "$INTEL_BINARY" \
    -output "$MACOS_DIR/$EXECUTABLE_NAME"
/bin/chmod 755 "$MACOS_DIR/$EXECUTABLE_NAME"
if ! /usr/bin/lipo "$MACOS_DIR/$EXECUTABLE_NAME" -verify_arch arm64 x86_64; then
    echo "Failed to create a Universal 2 executable." >&2
    exit 1
fi
/usr/bin/install -m 644 "$ROOT_DIR/Assets/Brand/app-icon-1024.png" "$RESOURCES_DIR/AppIcon.png"
if [[ ! -d "$SPARKLE_FRAMEWORK_SOURCE" ]]; then
    echo "Missing Sparkle framework: $SPARKLE_FRAMEWORK_SOURCE" >&2
    exit 1
fi
/usr/bin/ditto "$SPARKLE_FRAMEWORK_SOURCE" "$FRAMEWORKS_DIR/Sparkle.framework"
/usr/bin/install_name_tool \
    -add_rpath "@executable_path/../Frameworks" \
    "$MACOS_DIR/$EXECUTABLE_NAME"

case "$(/usr/bin/uname -m)" in
    arm64) ICON_GENERATOR="$ARM_BINARY" ;;
    x86_64) ICON_GENERATOR="$INTEL_BINARY" ;;
    *)
        echo "Unsupported build host architecture: $(/usr/bin/uname -m)" >&2
        exit 1
        ;;
esac
"$ICON_GENERATOR" --generate-app-icon "$RESOURCES_DIR/AppIcon.icns"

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
/usr/bin/plutil -insert SUFeedURL -string "https://liuhuazhong0801.github.io/secret-screen/appcast.xml" "$PLIST_PATH"
/usr/bin/plutil -insert SUPublicEDKey -string "UJSdTqSKl/+MYpPpHWB3w9yyN8SmWh8jmX6NCA3THWI=" "$PLIST_PATH"
/usr/bin/plutil -insert SUEnableAutomaticChecks -bool false "$PLIST_PATH"
/usr/bin/plutil -insert SUAllowsAutomaticUpdates -bool true "$PLIST_PATH"
/usr/bin/plutil -insert SUVerifyUpdateBeforeExtraction -bool true "$PLIST_PATH"
/usr/bin/plutil -insert SURequireSignedFeed -bool true "$PLIST_PATH"

/usr/bin/codesign --force --sign - --timestamp=none "$APP_DIR"

echo "Built: $APP_DIR"
