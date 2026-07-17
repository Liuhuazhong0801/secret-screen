#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Secret Screen"
APP_PATH="$ROOT_DIR/dist/$APP_NAME.app"
VERSION="$(/bin/cat "$ROOT_DIR/VERSION")"

"$ROOT_DIR/scripts/build-app.sh"

ARCHS="$(/usr/bin/lipo -archs "$APP_PATH/Contents/MacOS/SecretScreen")"
case "$ARCHS" in
    arm64) ARCH_LABEL="arm64" ;;
    x86_64) ARCH_LABEL="x86_64" ;;
    *) ARCH_LABEL="universal" ;;
esac

DMG_PATH="$ROOT_DIR/dist/Secret-Screen-v$VERSION-macOS-$ARCH_LABEL.dmg"
CHECKSUM_PATH="$DMG_PATH.sha256"
STAGING_DIR="$(/usr/bin/mktemp -d "$ROOT_DIR/dist/.dmg-staging.XXXXXX")"
RW_DMG="$ROOT_DIR/dist/.Secret-Screen-v$VERSION-macOS-$ARCH_LABEL.rw.dmg"
DEVICE=""

cleanup() {
    if [[ -n "$DEVICE" ]]; then
        /usr/bin/hdiutil detach "$DEVICE" -force >/dev/null 2>&1 || true
    fi
    /bin/rm -rf "$STAGING_DIR"
    /bin/rm -f "$RW_DMG"
}
trap cleanup EXIT

/usr/bin/ditto "$APP_PATH" "$STAGING_DIR/$APP_NAME.app"
/bin/ln -s /Applications "$STAGING_DIR/Applications"
/usr/bin/touch "$STAGING_DIR/.metadata_never_index"

/bin/rm -f "$DMG_PATH"
/bin/rm -f "$CHECKSUM_PATH"
/bin/rm -f "$RW_DMG"
/usr/bin/hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGING_DIR" \
    -format UDRW \
    -ov \
    "$RW_DMG"

DEVICE="$(
    /usr/bin/hdiutil attach \
        -readwrite \
        -noverify \
        -noautoopen \
        "$RW_DMG" | /usr/bin/awk 'NR == 1 { print $1 }'
)"

/usr/bin/osascript "$ROOT_DIR/scripts/configure-dmg.applescript" "$APP_NAME"
/bin/sync
/usr/bin/hdiutil detach "$DEVICE"
DEVICE=""

/usr/bin/hdiutil convert "$RW_DMG" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -ov \
    -o "$DMG_PATH"

/usr/bin/hdiutil verify "$DMG_PATH"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$APP_PATH"

echo "Built: $DMG_PATH"
DMG_BASENAME="$(/usr/bin/basename "$DMG_PATH")"
DMG_CHECKSUM="$(/usr/bin/shasum -a 256 "$DMG_PATH" | /usr/bin/awk '{ print $1 }')"
printf '%s  %s\n' "$DMG_CHECKSUM" "$DMG_BASENAME" > "$CHECKSUM_PATH"
echo "Checksum: $CHECKSUM_PATH"
/bin/cat "$CHECKSUM_PATH"
