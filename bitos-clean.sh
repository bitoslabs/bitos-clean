#!/bin/bash
# bitos-clean.sh — dev launcher (repo checkout).
# Installs nothing — just runs bin/bitos-clean from this directory.
# After `./install.sh`, the `bitos-clean` command works from anywhere.
exec "$(cd "$(dirname "$0")" && pwd)/bin/bitos-clean" "$@"
