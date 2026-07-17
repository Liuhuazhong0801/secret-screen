#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_PATH="$ROOT_DIR/dist/Secret Screen.app"
EXECUTABLE_NAME="SecretScreen"

if /usr/bin/pgrep -x "$EXECUTABLE_NAME" >/dev/null; then
    /usr/bin/pkill -TERM -x "$EXECUTABLE_NAME" || true
    for _ in {1..50}; do
        if ! /usr/bin/pgrep -x "$EXECUTABLE_NAME" >/dev/null; then
            break
        fi
        /bin/sleep 0.1
    done
fi

if /usr/bin/pgrep -x "$EXECUTABLE_NAME" >/dev/null; then
    echo "Unable to stop the previous $EXECUTABLE_NAME process" >&2
    exit 1
fi

/usr/bin/open "$APP_PATH"

for _ in {1..50}; do
    if /usr/bin/pgrep -x "$EXECUTABLE_NAME" >/dev/null; then
        exit 0
    fi
    /bin/sleep 0.1
done

echo "Failed to launch $EXECUTABLE_NAME" >&2
exit 1
