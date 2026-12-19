#!/bin/bash
# platform.sh — OS detection, per-platform paths, config loading, shared roots
# Supports: macOS, Linux, WSL, Windows (Git Bash / MSYS2 / Cygwin)

[ -n "$BASE_DIR" ] || BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# ---------- detection ----------
detect_platform() {
  case "$(uname -s)" in
    Darwin)                          PLATFORM="macos" ;;
    Linux)
      if grep -qi microsoft /proc/version 2>/dev/null; then PLATFORM="wsl"
      else PLATFORM="linux"; fi ;;
    MINGW*|MSYS*|CYGWIN*)            PLATFORM="windows" ;;
    *)                               PLATFORM="unknown" ;;
  esac
  case "$PLATFORM" in
    macos)   PLATFORM_BADGE="macOS" ;;
    linux)   PLATFORM_BADGE="Linux" ;;
    wsl)     PLATFORM_BADGE="WSL (Linux on Windows)" ;;
    windows) PLATFORM_BADGE="Windows / Git Bash" ;;
    *)       PLATFORM_BADGE="$PLATFORM" ;;
  esac
}

# ---------- per-platform paths ----------
set_platform_paths() {
  P_DOWNLOADS="$HOME/Downloads"
  case "$PLATFORM" in
    macos)
      P_USER_CACHE="$HOME/Library/Caches"
      P_USER_LOGS="$HOME/Library/Logs"
      P_TRASH="$HOME/.Trash"
      P_VSCODE="$HOME/Library/Application Support/Code"
      ;;
    windows)
      P_USER_CACHE="$HOME/AppData/Local/Temp"      # safe-to-clear cache-like dir
      P_USER_LOGS="$HOME/AppData/Local/CrashDumps"
      P_TRASH=""                                    # Recycle Bin handled via PowerShell
      P_VSCODE="$HOME/AppData/Roaming/Code"
      ;;
    linux|wsl)
      P_USER_CACHE="$HOME/.cache"
      P_USER_LOGS="$HOME/.local/state/logs"
      P_TRASH="$HOME/.local/share/Trash/files"
      P_VSCODE="$HOME/.config/Code"
      ;;
    *)
      P_USER_CACHE=""; P_USER_LOGS=""; P_TRASH=""; P_VSCODE=""
      ;;
  esac
}

# ---------- config ----------
# Load order (later wins):
#   1. src/config/defaults.conf  — bundled defaults
#   2. ~/.bitos-clean.conf       — user overrides (KEY=VALUE lines)
#      (legacy ~/.cleanmymac.conf is still honoured if present)
#
# Recognized keys:
#   PROJECT_ROOTS="/path/one /path/two"   # extra dirs to scan for project junk
#   CLEAN_AGE_DAYS=30                     # age threshold for archives/installers
_read_kv_config() { # $1 file — parses KEY=VALUE lines with # comments
  local f="$1" line key val p
  [ -f "$f" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    case "$line" in ''|' '*) continue ;; esac
    key="${line%%=*}"; key="${key// /}"
    [ "$key" = "$line" ] && continue          # not KEY=VALUE
    val="${line#*=}"
    case "$key" in
      PROJECT_ROOTS)
        for p in $val; do CONFIG_ROOTS[${#CONFIG_ROOTS[@]}]="$p"; done ;;
      CLEAN_AGE_DAYS)
        case "$val" in ''|*[!0-9]*) ;; *) BC_AGE_DAYS="$val" ;; esac ;;
    esac
  done < "$f"
}

load_config() {
  CONFIG_ROOTS=()
  BC_AGE_DAYS=30
  _read_kv_config "$BASE_DIR/src/config/defaults.conf"
  _read_kv_config "${BC_CONFIG:-$HOME/.bitos-clean.conf}"
  [ -f "$HOME/.bitos-clean.conf" ] || _read_kv_config "$HOME/.cleanmymac.conf"
  [ ${#CONFIG_ROOTS[@]:-0} -gt 0 ] && log "config: PROJECT_ROOTS=${CONFIG_ROOTS[*]}"
}

# default project roots when no config — only dirs that exist
default_project_roots() {
  local candidates
  case "$PLATFORM" in
    macos) candidates="$HOME/Desktop $HOME/Documents $HOME/Projects $HOME/dev $HOME/code" ;;
    *)     candidates="$HOME/Desktop $HOME/Documents $HOME/Projects $HOME/code $HOME/dev $HOME/src $HOME/source" ;;
  esac
  local c
  for c in $candidates; do
    [ -d "$c" ] && CONFIG_ROOTS[${#CONFIG_ROOTS[@]}]="$c"
  done
}

_project_roots() { # prints one root per line (config or defaults)
  local i r
  if [ ${#CONFIG_ROOTS[@]:-0} -eq 0 ]; then default_project_roots; fi
  for r in "${CONFIG_ROOTS[@]}"; do printf '%s\n' "$r"; done
}

# ---------- module availability ----------
module_enabled() { # 1=enabled
  case "$1" in
    xcode) [ "$PLATFORM" = "macos" ] ;;
    *)     return 0 ;;
  esac
}

enabled_modules() { # ordered list for display
  local out="system"
  [ "$PLATFORM" = "macos" ] && out="$out xcode"
  echo "$out android developer extras"
}

# platform-specific DNS flush command (printed/executed by system module)
dns_flush_cmd() {
  case "$PLATFORM" in
    macos)   echo "sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder" ;;
    linux|wsl) echo "sudo resolvectl flush-caches 2>/dev/null || sudo systemd-resolve --flush-caches" ;;
    windows) echo "ipconfig //FlushDNS" ;;
  esac
}

detect_platform
set_platform_paths
# load_config is invoked by the main script after ui.sh (logging) is loaded
