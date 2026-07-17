#!/usr/bin/env bash

set -euo pipefail

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <build|run|package> [arguments...]" >&2
    exit 2
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMMAND="$1"
shift

MODULE_CACHE="$ROOT_DIR/.build/ModuleCache"
SWIFTPM_CACHE="$ROOT_DIR/.build/swiftpm-cache"
SWIFTPM_CONFIG="$ROOT_DIR/.build/swiftpm-config"
SWIFTPM_SECURITY="$ROOT_DIR/.build/swiftpm-security"

mkdir -p "$MODULE_CACHE" "$SWIFTPM_CACHE" "$SWIFTPM_CONFIG" "$SWIFTPM_SECURITY"

export CLANG_MODULE_CACHE_PATH="$MODULE_CACHE"
export SWIFTPM_MODULECACHE_OVERRIDE="$MODULE_CACHE"

exec swift "$COMMAND" \
    --disable-sandbox \
    --cache-path "$SWIFTPM_CACHE" \
    --config-path "$SWIFTPM_CONFIG" \
    --security-path "$SWIFTPM_SECURITY" \
    --scratch-path "$ROOT_DIR/.build" \
    --manifest-cache local \
    "$@"
