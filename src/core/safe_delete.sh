#!/bin/bash
# safe_delete.sh — guarded deletion engine: path safety checks,
#          confirmed/quiet removal, session cleanup counters
# bash 3.2 compatible

[ -n "$BASE_DIR" ] || BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# ---------- cleanup counters ----------
CLEANED_KB=0
CLEANED_ITEMS=0
add_cleaned() { CLEANED_KB=$(( CLEANED_KB + ${1:-0} )); CLEANED_ITEMS=$(( CLEANED_ITEMS + 1 )); }

# ---------- path safety ----------
is_safe_path() { # only paths strictly inside $HOME may be touched
  case "$1" in
    "$HOME"/?*) return 0 ;;
    *)          return 1 ;;
  esac
}

# ---------- deletion (with spinner feedback) ----------
clean_contents() { # $1 dir  $2 label — remove contents, keep dir
  local dir="$1" label="${2:-$dir}" kb
  [ -d "$dir" ] || return 0
  is_safe_path "$dir" || { err "refusing unsafe path: $dir"; return 1; }
  kb=$(path_size "$dir")
  if [ "$DRY_RUN" = "1" ]; then
    ok "DRY-RUN: would clear ${dir} ($(fmt_size "$kb"))"
    return 0
  fi
  spin_start "Clearing ${label}"
  find "$dir" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
  spin_stop
  add_cleaned "$kb"
  log "CLEARED ${kb}KB  $dir"
  ok "Removed $(fmt_size "$kb") — ${label}"
}

rm_path() { # $1 path $2 label — remove path itself
  local dir="$1" label="${2:-$1}" kb
  [ -e "$dir" ] || return 0
  is_safe_path "$dir" || { err "refusing unsafe path: $dir"; return 1; }
  kb=$(path_size "$dir")
  if [ "$DRY_RUN" = "1" ]; then
    ok "DRY-RUN: would remove ${dir} ($(fmt_size "$kb"))"
    return 0
  fi
  spin_start "Removing ${label}"
  rm -rf "$dir"
  spin_stop
  add_cleaned "$kb"
  log "REMOVED  ${kb}KB  $dir"
  ok "Removed $(fmt_size "$kb") — ${label}"
}

rm_path_quiet() { # bulk variant — no per-item output (used with bar_*)
  local dir="$1" label="${2:-$1}" kb
  [ -e "$dir" ] || return 0
  is_safe_path "$dir" || return 1
  kb=$(path_size "$dir")
  if [ "$DRY_RUN" = "1" ]; then return 0; fi
  rm -rf "$dir"
  add_cleaned "$kb"
  log "REMOVED  ${kb}KB  $dir"
}

ask_clean_dir() { # $1 prompt $2 dir $3 default
  local prompt="$1" dir="$2" def="${3:-y}"
  [ -d "$dir" ] || return 0
  info "$(fmt_size "$(path_size "$dir")") in ${DIM}${dir}${R}"
  if ask "$prompt" "$def"; then clean_contents "$dir" "$dir"; fi
}
