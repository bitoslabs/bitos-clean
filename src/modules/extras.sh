#!/bin/bash
# extras.sh — backups, VMs, Docker data, node_modules/dart/rust project junk,
#            old installers, mail, VS Code — cross-platform

_collect_extra_junk() { # fills EX_JUNK_DIRS (node_modules/.dart_tool/rust targets)
  EX_JUNK_DIRS=()
  local root d
  while IFS= read -r root; do
    find "$root" -name .git -prune -o -type d -name node_modules -prune -print 2>/dev/null
    find "$root" -name .git -prune -o -type d -name ".dart_tool" -prune -print 2>/dev/null
    find "$root" -name .git -prune -o -type d -name target -prune -print 2>/dev/null
  done < <(_project_roots) | while IFS= read -r d; do
    # keep only real cargo target dirs (parent has Cargo.toml)
    case "$d" in */target)
      [ -f "$(dirname "$d")/Cargo.toml" ] && printf '%s\n' "$d" ;;
    *) printf '%s\n' "$d" ;;
    esac
  done > /tmp/cmm-junk.$$
  while IFS= read -r d; do
    [ -n "$d" ] && EX_JUNK_DIRS[${#EX_JUNK_DIRS[@]}]="$d"
  done < /tmp/cmm-junk.$$
  rm -f /tmp/cmm-junk.$$
}

_dl_old_installers() { # .dmg/.pkg in Downloads older than CLEAN_AGE_DAYS
  [ -d "$P_DOWNLOADS" ] || return 0
  find "$P_DOWNLOADS" -type f \( -name "*.dmg" -o -name "*.pkg" -o -name "*.msi" -o -name "*.exe" \) \
    -mtime +${BC_AGE_DAYS:-30} "$@" 2>/dev/null
}

# ---- scan ----------------------------------------------------------------
scan_extras() {
  TOTAL_KB=0
  local t=0 kb

  _collect_extra_junk
  local jk=0 d
  for d in "${EX_JUNK_DIRS[@]:-}"; do
    [ -z "$d" ] && continue
    jk=$((jk + $(path_size "$d")))
  done
  [ "$jk" -gt 0 ] && { add_row "$jk" "node_modules/dart/rust (${#EX_JUNK_DIRS[@]})" "re-install via npm/pnpm/cargo" 1; t=$((t+jk)); }

  case "$PLATFORM" in
    macos)
      kb=$(path_size "$HOME/Library/Mail Downloads"); [ "$kb" -gt 0 ] && { add_row "$kb" "Mail attachments cache" "~/Library/Mail Downloads" 1; t=$((t+kb)); }
      kb=$(path_size "$HOME/Library/Containers/com.apple.mail/Data/Library/Mail Downloads")
      [ "$kb" -gt 0 ] && { add_row "$kb" "Mail attachments (container)" "…/com.apple.mail/…" 1; t=$((t+kb)); }
      ;;
  esac

  kb=$(path_size "$HOME/Library/org.swift.swiftpm"); [ "$kb" -gt 0 ] && { add_row "$kb" "SwiftPM checkouts" "re-clones on next resolve" 1; t=$((t+kb)); }
  kb=$(path_size "$HOME/.konan");                    [ "$kb" -gt 0 ] && { add_row "$kb" "Kotlin/Native deps" "~/.konan (re-downloads)" 0; t=$((t+kb)); }
  kb=$(path_size "$HOME/.m2");                       [ "$kb" -gt 0 ] && { add_row "$kb" "Maven cache" "~/.m2 (re-downloads)" 0; t=$((t+kb)); }

  kb=$(path_size "$P_VSCODE/Cache"); kb=$((kb + $(path_size "$P_VSCODE/CachedData")))
  [ "$kb" -gt 0 ] && { add_row "$kb" "VS Code caches" "rebuilt on launch" 1; t=$((t+kb)); }
  kb=$(path_size "$HOME/Library/Developer/Instruments")
  [ "$kb" -gt 0 ] && { add_row "$kb" "Instruments traces" "profiler recordings" 0; t=$((t+kb)); }

  local inst
  inst=$(_dl_old_installers | wc -l | tr -d ' ')
  if [ "${inst:-0}" -gt 0 ]; then
    kb=$(_dl_old_installers -exec du -k {} + 2>/dev/null | awk '{s+=$1} END {print s+0}')
    add_row "$kb" "Old installers ($inst)" "~/Downloads — >${BC_AGE_DAYS:-30}d" 1; t=$((t+kb))
  fi

  # ---- report-only rows ----
  if [ "$PLATFORM" = "macos" ]; then
    kb=$(path_size "$HOME/Library/Application Support/MobileSync/Backup")
    [ "$kb" -gt 0 ] && add_row "$kb" "iOS device backups" "your iPhone backups — delete only if sure" 0
    local snaps=$(tmutil listlocalsnapshots / 2>/dev/null | grep -c "com.apple.TimeMachine" | tr -d ' ')
    [ "${snaps:-0}" -gt 0 ] && note "Time Machine local snapshots: $snaps (sudo-deletable in menu 7)"
    local dpath
    for dpath in "$HOME/Library/Containers/com.docker.docker/Data/Docker.raw" \
                 "$HOME/Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw"; do
      [ -f "$dpath" ] && { add_row "$(path_size "$dpath")" "Docker.raw disk" "reclaim via docker prune (menu 5)" 0; break; }
    done
  fi
  kb=$(path_size "$HOME/.rustup"); [ "$kb" -gt 0 ] && add_row "$kb" "Rust toolchains" "~/.rustup (report only)" 0
  kb=$(path_size "$HOME/.orbstack"); [ "$kb" -gt 0 ] && add_row "$kb" "OrbStack data" "~/.orbstack (report only)" 0
  local xc=$(ls -d /Applications/Xcode*.app 2>/dev/null | wc -l | tr -d ' ')
  [ "${xc:-0}" -gt 1 ] && note "multiple Xcode apps installed — delete old ones manually"

  TOTAL_KB=$t
}

# ---- clean ----------------------------------------------------------------
safe_clean_extras() {
  if [ "$PLATFORM" = "macos" ]; then
    clean_contents "$HOME/Library/Mail Downloads" "mail attachments cache"
    clean_contents "$HOME/Library/Containers/com.apple.mail/Data/Library/Mail Downloads" "mail attachments"
    clean_contents "$HOME/Library/org.swift.swiftpm" "SwiftPM checkouts"
  fi
}

clean_extras() {
  _collect_extra_junk
  if [ ${#EX_JUNK_DIRS[@]:-0} -gt 0 ]; then
    local d sum=0
    for d in "${EX_JUNK_DIRS[@]}"; do sum=$((sum + $(path_size "$d"))); done
    info "${#EX_JUNK_DIRS[@]} dirs — $(fmt_size "$sum") total"
    if ask "Delete all node_modules/.dart_tool/rust-target dirs? (re-install with npm/pnpm/cargo later)" y; then
      bar_start "Deleting project dirs" "${#EX_JUNK_DIRS[@]}"
      local n=0
      for d in "${EX_JUNK_DIRS[@]}"; do
        n=$((n+1))
        bar_update "$n" "$d"
        rm_path_quiet "$d" "project deps"
      done
      bar_finish
      [ "$DRY_RUN" = "1" ] && ok "DRY-RUN: would delete ${#EX_JUNK_DIRS[@]} dirs ($(fmt_size "$sum"))" \
                               || ok "Removed $(fmt_size "$sum") — ${#EX_JUNK_DIRS[@]} project dirs"
    fi
  fi

  if [ "$PLATFORM" = "macos" ]; then
    ask_clean_dir "Clean Mail attachment caches?" "$HOME/Library/Mail Downloads" y
    ask_clean_dir "Clean Mail attachments (container)?" \
      "$HOME/Library/Containers/com.apple.mail/Data/Library/Mail Downloads" y
    ask_clean_dir "Clean Instruments profiler traces?" "$HOME/Library/Developer/Instruments" n
  fi
  ask_clean_dir "Clean SwiftPM checkouts? (re-cloned on next resolve)" "$HOME/Library/org.swift.swiftpm" y
  ask_clean_dir "Clean Kotlin/Native ~/.konan? (large re-download)" "$HOME/.konan" n
  ask_clean_dir "Clean Maven ~/.m2? (re-downloads)" "$HOME/.m2" n
  ask_clean_dir "Clean VS Code caches? (close VS Code first)" "$P_VSCODE/Cache" y
  ask_clean_dir "Clean VS Code CachedData?" "$P_VSCODE/CachedData" y

  # old installers
  local inst f fkb=0
  inst=$(_dl_old_installers | wc -l | tr -d ' ')
  if [ "${inst:-0}" -gt 0 ]; then
    fkb=$(_dl_old_installers -exec du -k {} + 2>/dev/null | awk '{s+=$1} END {print s+0}')
    info "$inst old installers in Downloads — $(fmt_size "$fkb") (>.${BC_AGE_DAYS:-30} days)"
    if ask "Delete old installers?" y; then
      if [ "$DRY_RUN" = "1" ]; then
        ok "DRY-RUN: would delete $inst installers"
      else
        bar_start "Deleting installers" "$inst"
        local n=0
        while IFS= read -r f; do
          [ -z "$f" ] && continue
          n=$((n+1)); bar_update "$n" "$f"
          rm -f "$f" && log "Deleted installer $f"
        done < <(_dl_old_installers)
        bar_finish
        add_cleaned "$fkb"
        ok "Removed $(fmt_size "$fkb") — $inst old installers"
      fi
    fi
  fi

  # iOS device backups — dangerous, default No (macOS)
  if [ "$PLATFORM" = "macos" ]; then
    local bk="$HOME/Library/Application Support/MobileSync/Backup"
    if [ -d "$bk" ] && [ -n "$(ls -A "$bk" 2>/dev/null)" ]; then
      local b bkb
      bkb=$(path_size "$bk")
      warn "iOS device backups — $(fmt_size "$bkb") (full iPhone backups!)"
      find "$bk" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | while IFS= read -r b; do
        printf "  ${DIM}%s  %s  (%s)${R}\n" \
          "$(fmt_size "$(path_size "$b")")" "$(stat -f '%Sm' "$b")" "$(basename "$b")"
      done
      if ask "Delete ALL device backups? You will lose these restore points" n; then
        clean_contents "$bk" "iOS device backups"
      fi
    fi

    # Time Machine local snapshots (sudo)
    local snaps snap date
    snaps=$(tmutil listlocalsnapshots / 2>/dev/null | grep "com.apple.TimeMachine")
    if [ -n "$snaps" ]; then
      echo "$snaps" | sed 's/^/    /'
      if ask "Delete local Time Machine snapshots (needs sudo)?" n; then
        if sudo -n true 2>/dev/null; then
          spin_start "Deleting snapshots"
          while IFS= read -r snap; do
            date=${snap#com.apple.TimeMachine.}; date=${date%.local}
            sudo -n tmutil deletelocalsnapshots "$date" >/dev/null 2>&1
          done <<< "$snaps"
          spin_stop
          ok "Snapshots deleted"; log "Deleted TM local snapshots"
        else
          warn "Needs sudo — run manually per snapshot:"
          echo "    sudo tmutil deletelocalsnapshots <date>"
        fi
      fi
    fi
  fi
}
