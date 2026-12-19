#!/bin/bash
# test_core.sh — unit tests for BitOS Clean core (no external deps, no deletions)
# Run:  ./tests/test_core.sh   (or: tests/test_core.sh)
set +e

DIR="$(cd "$(dirname "$0")/.." && pwd)"
BASE_DIR="$DIR"
VERSION="test"
PLATFORM="macos"
PLATFORM_BADGE="macOS"
AUTO_YES=0
DRY_RUN=0
NO_COLOR=1

. "$DIR/src/core/logger.sh"  || { echo "FAIL: load logger.sh"; exit 1; }
. "$DIR/src/core/ui.sh"      || { echo "FAIL: load ui.sh"; exit 1; }
. "$DIR/src/core/safe_delete.sh" || { echo "FAIL: load safe_delete.sh"; exit 1; }
# platform.sh needs these after sourcing; mimic the main script
PASS=0; FAIL=0

t() { # t <desc> <expected> <actual>
  if [ "$2" = "$3" ]; then
    PASS=$((PASS+1)); printf "  ✔ %s\n" "$1"
  else
    FAIL=$((FAIL+1)); printf "  ✖ %s — expected [%s] got [%s]\n" "$1" "$2" "$3"
  fi
}

# ---------- fmt_size ----------
t "fmt_size 0 KB"       "0 KB"  "$(fmt_size 0)"
t "fmt_size 512 KB"     "512 KB" "$(fmt_size 512)"
t "fmt_size 2048 KB"    "2.0 MB" "$(fmt_size 2048)"
t "fmt_size 1572864 KB" "1.5 GB" "$(fmt_size 1572864)"

# ---------- is_safe_path ----------
HOME_DIR="$HOME"
t "safe: inside home"        0 "$(is_safe_path "$HOME_DIR/some/dir"; echo $?)"
t "unsafe: /etc"             1 "$(is_safe_path /etc; echo $?)"
t "unsafe: bare \$HOME"      1 "$(is_safe_path "$HOME_DIR"; echo $?)"
t "unsafe: home prefix trick" 1 "$(is_safe_path "${HOME_DIR}evil"; echo $?)"

# ---------- path_size never empty/NaN ----------
SB="$(mktemp -d)"; echo data > "$SB/f"
case "$(path_size "$SB")" in
  ''|*[!0-9]*) t "path_size returns number" "num" "NaN" ;;
  *)           t "path_size returns number" "num" "num" ;;
esac
t "path_size missing path -> 0" "0" "$(path_size /no/such/path/xyz)"

# ---------- safe delete: dry-run refuses to delete ----------
DRY_RUN=1
SANDBOX="$(mktemp -d)/inner"
mkdir -p "$SANDBOX"; echo data > "$SANDBOX/file"
rm_path "$SANDBOX" >/dev/null
[ -f "$SANDBOX/file" ] && t "dry-run deletes nothing" "kept" "kept" \
                      || t "dry-run deletes nothing" "kept" "deleted"
DRY_RUN=0

# ---------- safe delete: unsafe path refused ----------
OUT=$(rm_path "/tmp/definitely_not_home_$$_xyz" 2>&1)
t "unsafe path refused" "1" "$(rm_path "/etc/hosts" >/dev/null 2>&1; echo $?)"

# ---------- config parsing ----------
. "$DIR/src/core/platform.sh"
BC_CONFIG="$(mktemp)"
printf 'PROJECT_ROOTS=/tmp/a /tmp/b\nCLEAN_AGE_DAYS=45\n# comment\n' > "$BC_CONFIG"
CONFIG_ROOTS=(); BC_AGE_DAYS=30
_read_kv_config "$BC_CONFIG"
t "config: two roots"  "2" "${#CONFIG_ROOTS[@]}"
t "config: root value" "/tmp/a" "${CONFIG_ROOTS[0]}"
t "config: age days"   "45" "$BC_AGE_DAYS"
rm -f "$BC_CONFIG"

# config invalid number ignored
BC_CONFIG="$(mktemp)"
printf 'CLEAN_AGE_DAYS=abc\n' > "$BC_CONFIG"
BC_AGE_DAYS=30; _read_kv_config "$BC_CONFIG"
t "config: invalid number ignored" "30" "$BC_AGE_DAYS"
rm -f "$BC_CONFIG"

# ---------- bundled defaults.conf is valid ----------
t "defaults.conf exists" "yes" "$([ -f "$DIR/src/config/defaults.conf" ] && echo yes)"
BC_AGE_DAYS=30; CONFIG_ROOTS=()
_read_kv_config "$DIR/src/config/defaults.conf"
t "defaults: age 30" "30" "$BC_AGE_DAYS"

# ---------- modules load cleanly ----------
for m in system xcode android developer extras disk; do
  unset -f scan_$m clean_$m 2>/dev/null
done
. "$DIR/src/modules/system.sh"   && t "module system loads" ok ok   || t "module system loads" ok fail
. "$DIR/src/modules/xcode.sh"    && t "module xcode loads" ok ok    || t "module xcode loads" ok fail
. "$DIR/src/modules/android.sh"  && t "module android loads" ok ok  || t "module android loads" ok fail
. "$DIR/src/modules/developer.sh" && t "module developer loads" ok ok || t "module developer loads" ok fail
. "$DIR/src/modules/extras.sh"   && t "module extras loads" ok ok   || t "module extras loads" ok fail
. "$DIR/src/modules/disk.sh"     && t "module disk loads" ok ok     || t "module disk loads" ok fail

t "scan_system defined"    "func" "$(declare -f scan_system >/dev/null && echo func)"
t "scan_developer defined" "func" "$(declare -f scan_developer >/dev/null && echo func)"
t "scan_extras defined"    "func" "$(declare -f scan_extras >/dev/null && echo func)"

# ---------- result ----------
echo
printf "  %d passed, %d failed\n" "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
