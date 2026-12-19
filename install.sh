#!/bin/bash
# install.sh — put `bitos-clean` on your PATH
# Installs a symlink into the first writable bin dir of:
#   ~/.local/bin · /usr/local/bin · /opt/homebrew/bin
# (falls back to copying if symlinking is unavailable)
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET="$DIR/bin/bitos-clean"
[ -f "$TARGET" ] || { echo "error: bin/bitos-clean not found"; exit 1; }
chmod +x "$TARGET"

# candidate dirs already on PATH get priority
CANDIDATES="$HOME/.local/bin /usr/local/bin /opt/homebrew/bin"
BINDIR=""
for d in $CANDIDATES; do
  if [ -d "$d" ] && [ -w "$d" ]; then BINDIR="$d"; break; fi
done
# if none exists yet, create ~/.local/bin (no sudo ever needed)
if [ -z "$BINDIR" ]; then
  BINDIR="$HOME/.local/bin"
  mkdir -p "$BINDIR"
fi

if ln -sf "$TARGET" "$BINDIR/bitos-clean" 2>/dev/null; then
  echo "✔ linked $BINDIR/bitos-clean -> $TARGET"
else
  cp "$TARGET" "$BINDIR/bitos-clean"
  echo "✔ copied bin/bitos-clean -> $BINDIR/bitos-clean"
fi

case ":$PATH:" in
  *":$BINDIR:"*) ;;
  *)
    echo "⚠ $BINDIR is not on your PATH."
    echo "  Add this line to ~/.bashrc / ~/.zshrc:"
    echo "    export PATH=\"$BINDIR:\$PATH\""
    ;;
esac

# optional user config stub
CONF="$HOME/.bitos-clean.conf"
if [ ! -f "$CONF" ]; then
  {
    echo "# BitOS Clean — user config (KEY=VALUE, # comments)"
    echo "#PROJECT_ROOTS=\"$HOME/Projects\""
    echo "#CLEAN_AGE_DAYS=30"
  } > "$CONF"
  echo "✔ created $CONF (edit it any time)"
fi

echo "✔ Done — run: bitos-clean --help"
