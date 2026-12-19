#!/bin/bash
# ui.sh — presentation layer: colors, banner, spinner, progress bar,
#          buffered scan tables, sizing, confirmation
# bash 3.2 compatible

[ -n "$BASE_DIR" ] || BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# ---------- terminal & colors ----------
TTY=""
if [ -c /dev/tty ]; then
  if : 2>/dev/null > /dev/tty; then TTY=/dev/tty; fi
fi

if [ -t 1 ] && [ -z "$NO_COLOR" ]; then
  B=$'\e[1m'; DIM=$'\e[2m'; R=$'\e[0m'
  RED=$'\e[31m'; GREEN=$'\e[32m'; YELLOW=$'\e[33m'
  BLUE=$'\e[34m'; MAG=$'\e[35m'; CYAN=$'\e[36m'
else
  B=""; DIM=""; R=""; RED=""; GREEN=""; YELLOW=""; BLUE=""; MAG=""; CYAN=""
fi

# spinner frames: braille on UTF-8 terminals, ASCII elsewhere
case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in
  *[Uu][Tt][Ff]*) SPIN_FRAMES=( '⠋' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏' ) ;;
  *)              SPIN_FRAMES=( '|' '/' '-' '\' ) ;;
esac

# ---------- interactive state ----------
AUTO_YES="${AUTO_YES:-0}"
DRY_RUN="${DRY_RUN:-0}"

STEP_TOTAL=0
STEP_CURRENT=0

# ---------- immediate printing ----------
ok()    { printf "  ${GREEN}✔${R} %s\n" "$*"; }
warn()  { printf "  ${YELLOW}⚠${R} %s\n" "$*"; }
err()   { printf "  ${RED}✖${R} %s\n" "$*" >&2; }
info()  { printf "  ${BLUE}ℹ${R} %s\n" "$*"; }

section() { echo; printf "  ${B}${MAG}▸ %s${R}\n" "$*"; }
hr()      { printf "  ${DIM}%s${R}\n" "$(printf '%*s' 52 '' | tr ' ' '─')"; }

banner() {
  local W=44
  local bar p1 p2 p3
  bar=$(awk -v w="$W" 'BEGIN{ s=""; for(i=0;i<w;i++) s=s "─"; print s }')
  p1="       BitOS Clean"
  p2=" bitos.space"
  p3="   smart cleaning   v${VERSION}   [${PLATFORM_BADGE:-}]"
  printf "\n"
  printf "  ${B}${CYAN}╭%s╮${R}\n" "$bar"
  printf "  ${B}${CYAN}│${R}${B}%s${R}${DIM}%s${R}%*s${B}${CYAN}│${R}\n" "$p1" "$p2" $((W - ${#p1} - ${#p2})) ""
  printf "  ${B}${CYAN}│${R}${DIM}%s${R}%*s${B}${CYAN}│${R}\n" "$p3" $((W - ${#p3})) ""
  printf "  ${B}${CYAN}╰%s╯${R}\n" "$bar"
}

pause_enter() { echo; read -p "  Press Enter to continue..." _; }

# ---------- cursor & spinner ----------
_hide_cursor() { [ -n "$TTY" ] && printf '\e[?25l' 2>/dev/null > "$TTY"; }
_show_cursor() { [ -n "$TTY" ] && printf '\e[?25h' 2>/dev/null > "$TTY"; }

spin_start() { # $1 message — animate while foreground work runs
  SPIN_MSG="${1:-working…}"
  [ -n "$SPIN_PID" ] && spin_stop
  [ -n "$TTY" ] || return 0
  _hide_cursor
  (
    i=0; n=${#SPIN_FRAMES[@]}
    while :; do
      printf '\r  %s%s%s %s' "$CYAN" "${SPIN_FRAMES[$i]}" "$R" "$SPIN_MSG" 2>/dev/null > "$TTY"
      i=$(( (i + 1) % n ))
      sleep 0.1
    done
  ) &
  SPIN_PID=$!
}

spin_stop() {
  if [ -n "${SPIN_PID:-}" ]; then
    kill "$SPIN_PID" 2>/dev/null
    wait "$SPIN_PID" 2>/dev/null
    SPIN_PID=""
  fi
  [ -n "$TTY" ] && printf '\r\033[K' 2>/dev/null > "$TTY"
  _show_cursor
}

# ---------- progress bar ----------
BAR_TOTAL=0; BAR_CURRENT=0
bar_start() { BAR_TOTAL="${2:-0}"; BAR_CURRENT=0; spin_stop; }

bar_update() { # $1 current index  $2 item name
  BAR_CURRENT="$1"
  [ -n "$TTY" ] || return 0
  local w=22 filled item width_max
  filled=$(( BAR_CURRENT * w / (BAR_TOTAL > 0 ? BAR_TOTAL : 1) ))
  local bar
  bar=$(awk -v f="$filled" -v w="$w" 'BEGIN{ s=""; for(i=0;i<f;i++) s=s "█"; for(i=f;i<w;i++) s=s "░"; print s }')
  width_max=$(( ${COLUMNS:-80} - 34 ))
  item=$(printf '%s' "$2" | awk -v n="$width_max" \
    '{ if (length($0) > n) print "…" substr($0, length($0)-n+2); else print }')
  printf '\r  %s[%s%s%s]%s %d/%d  %s' "$CYAN" "$GREEN" "$bar" "$CYAN" "$R" \
    "$BAR_CURRENT" "$BAR_TOTAL" "$item" 2>/dev/null > "$TTY"
}

bar_finish() { [ -n "$TTY" ] && printf '\r\033[K' 2>/dev/null > "$TTY"; }

# ---------- buffered scan tables ----------
# modules call add_row/note during scan_* (while a spinner may run);
# the driver renders everything after spin_stop — no output clashes.
ROWS=(); NOTES=()
reset_rows() { ROWS=(); NOTES=(); }

add_row() { # kb label hint flag(1=safe, 0=risky)
  ROWS[${#ROWS[@]}]="$1|$2|$3|${4:-1}"
}
note() { NOTES[${#NOTES[@]}]="$*"; }   # printed with info() at render time

print_row() { # kb label hint
  printf "  ${CYAN}%8s${R}  %-30s ${DIM}%s${R}\n" "$(fmt_size "$1")" "$2" "${3:-}"
}

render_module() { # $1 title
  local title="$1" r kb label hint flag grand=0
  section "$title"
  for r in "${ROWS[@]}"; do
    [ -z "$r" ] && continue
    IFS='|' read -r kb label hint flag <<EOF
$r
EOF
    print_row "$kb" "$label" "$hint"
    [ "$flag" = "0" ] && grand=$((grand + kb))
  done
  local n
  for n in "${NOTES[@]}"; do [ -n "$n" ] && info "$n"; done
  [ ${#ROWS[@]} -eq 0 ] && [ ${#NOTES[@]} -eq 0 ] && info "Nothing found."
}

# ---------- sizing ----------
fmt_size() { # KB -> human
  awk -v k="${1:-0}" 'BEGIN{
    if (k >= 1073741824)   printf "%.1f TB", k/1073741824;
    else if (k >= 1048576) printf "%.1f GB", k/1048576;
    else if (k >= 1024)    printf "%.1f MB", k/1024;
    else if (k >= 1)       printf "%d KB", k;
    else                   printf "0 KB";
  }'
}

path_size() { # path -> KB (never empty)
  local k=""
  if [ -e "$1" ]; then
    k=$(du -sk "$1" 2>/dev/null | cut -f1)
  fi
  case "$k" in ''|*[!0-9]*) echo 0 ;; *) echo "$k" ;; esac
}

# ---------- confirmation ----------
ask() { # $1 prompt  $2 default y|n -> 0 = yes
  local def="${2:-y}" ans suffix
  if [ "$def" = "y" ]; then suffix="Y/n"; else suffix="y/N"; fi
  if [ "$AUTO_YES" = "1" ]; then
    [ "$def" = "y" ] && { log "AUTO-YES: $1"; return 0; } || return 1
  fi
  read -p "  ${YELLOW}$1${R} ${DIM}[$suffix]${R}: " ans || ans="$def"
  ans=$(printf '%s' "$ans" | tr '[:upper:]' '[:lower:]')
  [ -z "$ans" ] && ans="$def"
  case "$ans" in y|yes) return 0 ;; *) return 1 ;; esac
}

require_cmd() { command -v "$1" >/dev/null 2>&1; }
