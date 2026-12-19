#!/bin/bash
# disk.sh — disk usage report + big file finder

disk_report() {
  section "Disk Usage"
  df -h / | sed -n '1,2p' | sed 's/^/  /'
  echo
  printf "  ${B}Top folders in your home:${R}\n"
  {
    du -sh "$HOME"/* 2>/dev/null
    du -sh "$HOME"/Library "$HOME"/.gradle "$HOME"/.android "$HOME"/.cargo \
          "$HOME"/.npm "$HOME"/.docker "$HOME"/go 2>/dev/null
  } | sort -rh | head -18 | while IFS= read -r line; do
    printf "  ${CYAN}%s${R}\n" "$line"
  done
}

big_files() {
  section "Large Files Finder"
  local mb=500
  read -p "  Minimum file size in MB [500]: " input
  case "${input:-500}" in
    ''|*[!0-9]*) mb=500 ;;
    *) mb="$input" ;;
  esac
  info "Scanning for files > ${mb}MB in ${HOME} (this can take a minute)…"
  find "$HOME" -type f -size +$((mb * 1024))k 2>/dev/null \
    -exec du -k {} + 2>/dev/null | sort -rn | head -30 | \
  while IFS=$'\t' read -r kb path; do
    [ -n "$path" ] || continue
    printf "  ${CYAN}%10s${R}  %s\n" "$(fmt_size "$kb")" "$path"
  done
  warn "Delete manually anything you no longer need (sizes are exact, paths are real files)."
}

clean_disk_menu() {
  while true; do
    section "Disk Analyzer"
    cat <<EOF
   1) Disk usage report
   2) Find large files
   b) Back
EOF
    read -p "  Select: " c
    case "$c" in
      1) disk_report; pause_enter ;;
      2) big_files;  pause_enter ;;
      b|B|q|Q) return 0 ;;
      *) warn "Invalid choice" ;;
    esac
  done
}
