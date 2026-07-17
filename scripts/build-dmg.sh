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
STAGING_DIR="$(/usr/bin/mktemp -d "$ROOT_DIR/dist/dmg-staging.XXXXXX")"
MOUNT_DIR="$(/usr/bin/mktemp -d "$ROOT_DIR/dist/.dmg-mount.XXXXXX")"
DEVICE=""

cleanup() {
    if [[ -n "$DEVICE" ]]; then
        /usr/bin/hdiutil detach "$DEVICE" -force >/dev/null 2>&1 || true
    fi
    /bin/rm -rf "$STAGING_DIR"
    /bin/rm -rf "$MOUNT_DIR"
}
trap cleanup EXIT

/usr/bin/ditto "$APP_PATH" "$STAGING_DIR/$APP_NAME.app"
/bin/ln -s /Applications "$STAGING_DIR/Applications"
/usr/bin/touch "$STAGING_DIR/.metadata_never_index"

/bin/rm -f "$DMG_PATH"
/bin/rm -f "$CHECKSUM_PATH"
/usr/bin/osascript "$ROOT_DIR/scripts/configure-dmg.applescript" "$STAGING_DIR"
for _ in {1..40}; do
    [[ -f "$STAGING_DIR/.DS_Store" ]] && break
    /bin/sleep 0.25
done
if [[ ! -f "$STAGING_DIR/.DS_Store" ]]; then
    echo "Finder did not persist the DMG layout (.DS_Store is missing)." >&2
    exit 1
fi

/usr/bin/hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGING_DIR" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -ov \
    "$DMG_PATH"

/usr/bin/hdiutil verify "$DMG_PATH"

DEVICE="$(
    /usr/bin/hdiutil attach \
        -readonly \
        -noverify \
        -noautoopen \
        -mountpoint "$MOUNT_DIR" \
        "$DMG_PATH" | /usr/bin/awk 'NR == 1 { print $1 }'
)"
if [[ ! -f "$MOUNT_DIR/.DS_Store" ]]; then
    echo "Final DMG is missing its Finder layout (.DS_Store)." >&2
    exit 1
fi
/usr/bin/hdiutil detach "$DEVICE"
DEVICE=""

/usr/bin/codesign --verify --deep --strict --verbose=2 "$APP_PATH"

echo "Built: $DMG_PATH"
DMG_BASENAME="$(/usr/bin/basename "$DMG_PATH")"
DMG_CHECKSUM="$(/usr/bin/shasum -a 256 "$DMG_PATH" | /usr/bin/awk '{ print $1 }')"
printf '%s  %s\n' "$DMG_CHECKSUM" "$DMG_BASENAME" > "$CHECKSUM_PATH"
echo "Checksum: $CHECKSUM_PATH"
/bin/cat "$CHECKSUM_PATH"
