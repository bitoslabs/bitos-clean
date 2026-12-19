#!/bin/bash
# install.sh — put `bitos-clean` on your PATH
# Installs a symlink into the first writable bin dir of:
#   ~/.local/bin · /usr/local/bin · /opt/homebrew/bin
# (falls back to copying if symlinking is unavailable)
#
# Local:  ./install.sh
# Remote: curl -fsSL https://raw.githubusercontent.com/bitos-space/bitos-clean/main/install.sh | bash
set -e

# ---------- remote mode (curl | bash) ----------
# When piped into bash there is no script on disk, so download the repo
# first, then re-run the real installer from the checkout.
SELF="${BASH_SOURCE[0]:-$0}"
if [ ! -f "$SELF" ]; then
  REPO="${BC_REPO:-bitos-space/bitos-clean}"
  TMP="$(mktemp -d)"
  echo "▸ Downloading $REPO …"
  curl -fsSL "https://codeload.github.com/$REPO/tar.gz/refs/heads/main" \
    | tar -xz -C "$TMP" || { echo "error: could not download $REPO"; exit 1; }
  echo "▸ Installing …"
  exec bash "$TMP/${REPO#*/}-main/install.sh" "$@"
fi

DIR="$(cd "$(dirname "$SELF")" && pwd)"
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
