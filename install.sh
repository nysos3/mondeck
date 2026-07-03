#!/usr/bin/env bash
#
# install.sh - symlink mondeck into a bin directory on your PATH.
#
# Usage: ./install.sh [BINDIR]   (default: ~/bin)

set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)/mondeck"
BIN="${1:-$HOME/bin}"

mkdir -p "$BIN"
ln -sf "$SRC" "$BIN/mondeck"
echo "linked $BIN/mondeck -> $SRC"

case ":$PATH:" in
    *":$BIN:"*) ;;
    *) echo "note: $BIN is not on your PATH — add it in your shell rc." ;;
esac

for d in kscreen-doctor jq; do
    command -v "$d" >/dev/null 2>&1 || echo "warning: missing dependency: $d"
done
