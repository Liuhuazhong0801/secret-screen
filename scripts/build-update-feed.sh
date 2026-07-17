#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(/bin/cat "$ROOT_DIR/VERSION")"
APP_PATH="$ROOT_DIR/dist/Secret Screen.app"

if [[ ! -d "$APP_PATH" ]]; then
    echo "Missing app bundle. Run make dmg first." >&2
    exit 1
fi

if ! /usr/bin/lipo "$APP_PATH/Contents/MacOS/SecretScreen" -verify_arch arm64 x86_64; then
    echo "Secret Screen.app is not a Universal 2 build." >&2
    exit 1
fi
ARCH_LABEL="universal"

DMG_NAME="Secret-Screen-v$VERSION-macOS-$ARCH_LABEL.dmg"
DMG_PATH="$ROOT_DIR/dist/$DMG_NAME"
UPDATES_DIR="$(/usr/bin/mktemp -d "$ROOT_DIR/dist/update-feed.XXXXXX")"
RELEASE_URL="https://github.com/Liuhuazhong0801/secret-screen/releases/tag/v$VERSION"
DOWNLOAD_PREFIX="https://github.com/Liuhuazhong0801/secret-screen/releases/download/v$VERSION/"

cleanup() {
    /bin/rm -rf "$UPDATES_DIR"
}
trap cleanup EXIT

if [[ ! -f "$DMG_PATH" ]]; then
    echo "Missing update archive: $DMG_PATH" >&2
    exit 1
fi

SPARKLE_BIN_DIR="$("$ROOT_DIR/scripts/install-sparkle-tools.sh")"
/usr/bin/ditto "$DMG_PATH" "$UPDATES_DIR/$DMG_NAME"

"$SPARKLE_BIN_DIR/generate_appcast" \
    --download-url-prefix "$DOWNLOAD_PREFIX" \
    --full-release-notes-url "$RELEASE_URL" \
    --link "https://www.secret-screen.cn/" \
    --maximum-deltas 0 \
    --versions "$(/bin/cat "$ROOT_DIR/BUILD_NUMBER")" \
    "$UPDATES_DIR"

if [[ ! -f "$UPDATES_DIR/appcast.xml" ]]; then
    echo "Sparkle did not generate appcast.xml." >&2
    exit 1
fi

"$SPARKLE_BIN_DIR/sign_update" --verify "$UPDATES_DIR/appcast.xml"
ARCHIVE_SIGNATURE="$(
    /usr/bin/xmllint \
        --xpath 'string(/*[local-name()="rss"]/*[local-name()="channel"]/*[local-name()="item"]/*[local-name()="enclosure"]/@*[local-name()="edSignature"])' \
        "$UPDATES_DIR/appcast.xml"
)"
if [[ -z "$ARCHIVE_SIGNATURE" ]]; then
    echo "Sparkle appcast has no archive signature." >&2
    exit 1
fi
"$SPARKLE_BIN_DIR/sign_update" --verify "$DMG_PATH" "$ARCHIVE_SIGNATURE"

/usr/bin/ditto "$UPDATES_DIR/appcast.xml" "$ROOT_DIR/dist/appcast.xml"
echo "Built: $ROOT_DIR/dist/appcast.xml"
