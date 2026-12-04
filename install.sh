#!/usr/bin/env bash
#
# install.sh — install the android-linux-scripts into a PATH directory.
#
# Usage:
#   ./install.sh                 install to /usr/local/bin (root) or ~/.local/bin
#   ./install.sh <dir>           install to a custom directory
#
# Idempotent: safe to re-run to update previously installed copies.

set -eu

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
SCRIPTS=(fix-electron-apps restore-dock-icons update-cursor list-scripts kill-port)

TARGET=${1:-}
if [ -z "$TARGET" ]; then
    if [ "$(id -u)" = "0" ] && [ -d /usr/local/bin ]; then
        TARGET=/usr/local/bin
    else
        TARGET="$HOME/.local/bin"
    fi
fi

mkdir -p "$TARGET"
case ":$PATH:" in
    *":$TARGET:"*) ;;
    *) echo "NOTE: $TARGET is not in your PATH. Add it, e.g.:" >&2
       echo "      echo 'export PATH=\"$TARGET:\$PATH\"' >> ~/.bashrc" >&2 ;;
esac

for s in "${SCRIPTS[@]}"; do
    if [ ! -f "$SCRIPT_DIR/$s" ]; then
        echo "SKIP (missing): $s" >&2
        continue
    fi
    install -m 755 "$SCRIPT_DIR/$s" "$TARGET/$s"
    echo "installed: $TARGET/$s"
done

echo
echo "Done. Try: list-scripts"
