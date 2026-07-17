#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SPARKLE_VERSION="2.9.4"
SPARKLE_ARCHIVE_SHA256="ce89daf967db1e1893ed3ebd67575ed82d3902563e3191ca92aaec9164fbdef9"
TOOLS_ROOT="$ROOT_DIR/.build/sparkle-tools/$SPARKLE_VERSION"
BIN_DIR="$TOOLS_ROOT/bin"
ARCHIVE_PATH="$ROOT_DIR/.build/sparkle-tools/Sparkle-$SPARKLE_VERSION.tar.xz"

if [[ -x "$BIN_DIR/generate_appcast" && -x "$BIN_DIR/sign_update" ]]; then
    echo "$BIN_DIR"
    exit 0
fi

/bin/mkdir -p "$ROOT_DIR/.build/sparkle-tools"
/usr/bin/curl \
    -L \
    --fail \
    --silent \
    --show-error \
    -o "$ARCHIVE_PATH" \
    "https://github.com/sparkle-project/Sparkle/releases/download/$SPARKLE_VERSION/Sparkle-$SPARKLE_VERSION.tar.xz"

ACTUAL_SHA256="$(/usr/bin/shasum -a 256 "$ARCHIVE_PATH" | /usr/bin/awk '{ print $1 }')"
if [[ "$ACTUAL_SHA256" != "$SPARKLE_ARCHIVE_SHA256" ]]; then
    echo "Sparkle tools checksum mismatch." >&2
    exit 1
fi

/bin/rm -rf "$TOOLS_ROOT"
/bin/mkdir -p "$TOOLS_ROOT"
/usr/bin/tar -xJf "$ARCHIVE_PATH" -C "$TOOLS_ROOT" --strip-components=1

if [[ ! -x "$BIN_DIR/generate_appcast" || ! -x "$BIN_DIR/sign_update" ]]; then
    echo "Sparkle tools are incomplete after extraction." >&2
    exit 1
fi

echo "$BIN_DIR"
