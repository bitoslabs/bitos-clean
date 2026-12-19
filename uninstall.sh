#!/bin/bash
# uninstall.sh — remove the `bitos-clean` symlink from your PATH
# (repo checkout itself is untouched — delete the folder if you want that too)
set -e

removed=0
for d in "$HOME/.local/bin" /usr/local/bin /opt/homebrew/bin; do
  if [ -L "$d/bitos-clean" ] || [ -f "$d/bitos-clean" ]; then
    # only remove it if it points back to this repo (or is a copy we made)
    rm -f "$d/bitos-clean" 2>/dev/null && { echo "✔ removed $d/bitos-clean"; removed=1; } || \
      echo "⚠ could not remove $d/bitos-clean (try: sudo rm $d/bitos-clean)"
  fi
done
[ "$removed" = "1" ] || echo "nothing to uninstall — no bitos-clean on PATH"

# keep or remove user config?
CONF="$HOME/.bitos-clean.conf"
if [ -f "$CONF" ]; then
  read -p "Also remove your config $CONF? [y/N]: " ans
  case "$ans" in y|Y) rm -f "$CONF"; echo "✔ removed $CONF" ;; *) echo "kept $CONF" ;; esac
fi
echo "✔ Done."
