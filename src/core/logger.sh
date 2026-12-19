#!/bin/bash
# logger.sh — file logging + session summary
# bash 3.2 compatible

[ -n "$BASE_DIR" ] || BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# ---------- state ----------
LOG_DIR="$BASE_DIR/logs"
mkdir -p "$LOG_DIR" 2>/dev/null
LOG_FILE="${LOG_FILE:-$LOG_DIR/bitos-clean-$(date +%Y%m%d-%H%M%S).log}"

# ---------- logging ----------
now() { date '+%Y-%m-%d %H:%M:%S'; }
log() { printf '[%s] %s\n' "$(now)" "$*" >> "$LOG_FILE"; }

print_summary() {
  echo; hr
  if [ "$CLEANED_KB" -gt 0 ]; then
    printf "  ${GREEN}${B}✔ Freed %s${R} ${DIM}(%d items cleaned)${R}\n" \
      "$(fmt_size "$CLEANED_KB")" "$CLEANED_ITEMS"
  else
    printf "  ${DIM}Nothing was deleted this session.${R}\n"
  fi
  printf "  ${DIM}Log: %s${R}\n" "$LOG_FILE"
  hr; echo
}
