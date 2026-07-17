#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(/bin/cat "$ROOT_DIR/VERSION")"
APP_PATH="$ROOT_DIR/dist/Secret Screen.app"

if [[ ! -d "$APP_PATH" ]]; then
    echo "Missing app bundle. Run make dmg first." >&2
    exit 1
fi

ARCHS="$(/usr/bin/lipo -archs "$APP_PATH/Contents/MacOS/SecretScreen")"
case "$ARCHS" in
    arm64) ARCH_LABEL="arm64" ;;
    x86_64) ARCH_LABEL="x86_64" ;;
    *) ARCH_LABEL="universal" ;;
esac

DMG_NAME="Secret-Screen-v$VERSION-macOS-$ARCH_LABEL.dmg"
DMG_PATH="$ROOT_DIR/dist/$DMG_NAME"
UPDATES_DIR="$ROOT_DIR/dist/updates"
RELEASE_URL="https://github.com/Liuhuazhong0801/secret-screen/releases/tag/v$VERSION"
DOWNLOAD_PREFIX="https://github.com/Liuhuazhong0801/secret-screen/releases/download/v$VERSION/"

if [[ ! -f "$DMG_PATH" ]]; then
    echo "Missing update archive: $DMG_PATH" >&2
    exit 1
fi

SPARKLE_BIN_DIR="$("$ROOT_DIR/scripts/install-sparkle-tools.sh")"
/bin/mkdir -p "$UPDATES_DIR"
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
