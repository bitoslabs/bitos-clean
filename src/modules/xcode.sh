#!/bin/bash
# xcode.sh — DerivedData, Archives, DeviceSupport, CoreSimulator junk,
#            orphaned devices and duplicate simulator runtimes (macOS only)

# ---- simulator runtime helpers ------------------------------------------
_uuid_re() {
  local H='[0-9A-F]'
  printf '%s' "$H$H$H$H$H$H$H$H-$H$H$H$H-$H$H$H$H-$H$H$H$H-$H$H$H$H$H$H$H$H$H$H$H$H"
}

_sim_runtimes_db() { # "version|build|uuid|kb" lines
  require_cmd xcrun || return 0
  xcrun simctl runtime list -v 2>/dev/null | \
  awk -v re="$(_uuid_re)" '
    $0 ~ re { line = $0; next }
    /^ *Size:/ { if (line != "") { sub(/^ */, ""); print line "|" $0; line = "" } }
  ' | while IFS='|' read -r line sizestr; do
    [ -z "$line" ] && continue
    local ver build uuid kb
    ver=$(printf '%s' "$line"   | sed -E 's/^([^ ]+ [^ ]+) \([^)]*\) - .*/\1/')
    build=$(printf '%s' "$line" | sed -E 's/^[^ ]+ [^ ]+ \(([^)]*)\) - .*/\1/')
    uuid=${line##* - }
    kb=$(printf '%s' "$sizestr" | sed -E 's/^Size: *//' | \
         awk '{ v=$1; if (v ~ /G/) {printf "%d", v*1048576} else if (v ~ /M/) {printf "%d", v*1024} else if (v ~ /K/) {gsub(/K/,"",v); printf "%d", v} else printf "%d", v*1048576 }')
    printf '%s|%s|%s|%s\n' "$ver" "$build" "$uuid" "${kb:-0}"
  done | sort
}

_find_dup_runtimes() { # fills XC_DUP_* arrays (older duplicates)
  XC_DUP_VER=(); XC_DUP_UUID=(); XC_DUP_KB=(); XC_DUP_INFO=()
  local db
  db=$(mktemp /tmp/cmm-rt.XXXXXX)
  _sim_runtimes_db > "$db"
  [ -s "$db" ] || { rm -f "$db"; return 0; }

  local dupvers ver line build uuid kb keeper
  dupvers=$(cut -d'|' -f1 "$db" | uniq -d)

  while IFS= read -r ver; do
    [ -z "$ver" ] && continue
    local builds=() uuids=() kbs=() i
    while IFS='|' read -r v b u k; do
      [ "$v" = "$ver" ] || continue
      builds[${#builds[@]}]="$b"; uuids[${#uuids[@]}]="$u"; kbs[${#kbs[@]}]="$k"
    done < "$db"

    [ "${#uuids[@]}" -lt 2 ] && continue

    # keeper: release-style build wins (ends in a digit, shorter string)
    # — e.g. 24B8117 stays, seed build 24B91016s gets flagged as duplicate
    local keeper
    keeper=$(printf '%s\n' "${builds[@]}" | \
      awk '{ printf "%d%04d%s\n", ($0 ~ /[0-9]$/) ? 0 : 1, length($0), $0 }' | \
      sort | head -1 | cut -c6-)

    for i in "${!builds[@]}"; do
      if [ "${builds[$i]}" != "$keeper" ]; then
        XC_DUP_VER[${#XC_DUP_VER[@]}]="$ver"
        XC_DUP_UUID[${#XC_DUP_UUID[@]}]="${uuids[$i]}"
        XC_DUP_KB[${#XC_DUP_KB[@]}]="${kbs[$i]}"
        XC_DUP_INFO[${#XC_DUP_INFO[@]}]="${builds[$i]}"
      fi
    done
  done <<< "$dupvers"
  rm -f "$db"
}

_unavail_devices_count() {
  require_cmd xcrun || { echo 0; return; }
  xcrun simctl list devices 2>/dev/null | grep -c "(unavailable)" | tr -d ' '
}

# ---- scan ----------------------------------------------------------------
scan_xcode() {
  TOTAL_KB=0
  require_cmd xcodebuild || { note "Xcode not installed — skipped."; return 0; }
  local t=0 kb

  kb=$(path_size "$HOME/Library/Developer/Xcode/DerivedData")
  add_row "$kb" "DerivedData (build cache)" "…/Xcode/DerivedData" 1; t=$((t+kb))

  kb=$(path_size "$HOME/Library/Developer/Xcode/Archives")
  add_row "$kb" "Archives (.xcarchive)" "…/Xcode/Archives" 0; t=$((t+kb))

  local ds
  for ds in "iOS DeviceSupport" "watchOS DeviceSupport" "tvOS DeviceSupport" \
            "xrOS DeviceSupport" "visionOS DeviceSupport"; do
    kb=$(path_size "$HOME/Library/Developer/Xcode/$ds")
    [ "$kb" -gt 0 ] && { add_row "$kb" "$ds" "symbol caches (regenerable)" 0; t=$((t+kb)); }
  done

  kb=$(path_size "$HOME/Library/Developer/CoreSimulator/Caches")
  add_row "$kb" "Simulator caches" "…/CoreSimulator/Caches" 1; t=$((t+kb))
  kb=$(path_size "$HOME/Library/Developer/CoreSimulator/Temp")
  add_row "$kb" "Simulator temp" "…/CoreSimulator/Temp" 1; t=$((t+kb))
  kb=$(path_size "$HOME/Library/Caches/com.apple.dt.Xcode")
  [ "$kb" -gt 0 ] && { add_row "$kb" "Xcode module cache" "~/Library/Caches/com.apple.dt.Xcode" 1; t=$((t+kb)); }

  local un=$(_unavail_devices_count)
  [ "${un:-0}" -gt 0 ] && note "$un orphaned simulator devices (removed by clean)"

  _find_dup_runtimes
  local i
  for i in "${!XC_DUP_UUID[@]}"; do
    add_row "${XC_DUP_KB[$i]}" "DUPLICATE sim runtime" \
      "build ${XC_DUP_INFO[$i]} — ${XC_DUP_UUID[$i]}" 0
  done
  [ ${#XC_DUP_UUID[@]} -gt 0 ] && \
    note "duplicate runtimes conflict with your SDK — remove them (menu 3 / --clean xcode)"

  TOTAL_KB=$t
}

# ---- clean ----------------------------------------------------------------
safe_clean_xcode() {
  require_cmd xcodebuild || return 0
  clean_contents "$HOME/Library/Developer/Xcode/DerivedData" "Xcode DerivedData"
  clean_contents "$HOME/Library/Developer/CoreSimulator/Caches" "simulator caches"
  clean_contents "$HOME/Library/Developer/CoreSimulator/Temp"   "simulator temp"
  require_cmd xcrun && xcrun simctl delete unavailable >/dev/null 2>&1
  log "Deleted unavailable simulator devices"
}

clean_xcode() {
  require_cmd xcodebuild || { info "Xcode not installed — skipping."; return 0; }
  ask_clean_dir "Clean ALL DerivedData? (next build will be slower once)" \
    "$HOME/Library/Developer/Xcode/DerivedData" y

  local arch="$HOME/Library/Developer/Xcode/Archives"
  if [ -d "$arch" ]; then
    local old oldkb
    old=$(find "$arch" -type d -name "*.xcarchive" -mtime +${BC_AGE_DAYS:-30} 2>/dev/null | wc -l | tr -d ' ')
    oldkb=$(find "$arch" -type d -name "*.xcarchive" -mtime +${BC_AGE_DAYS:-30} -exec du -sk {} + 2>/dev/null | awk '{s+=$1} END {print s+0}')
    if [ "$old" -gt 0 ]; then
      info "$old archives older than ${BC_AGE_DAYS:-30} days — $(fmt_size "$oldkb")"
      if ask "Delete those $old old archives? (recent ones are kept)" n; then
        if [ "$DRY_RUN" = "1" ]; then
          ok "DRY-RUN: would delete $old old archives"
        else
          spin_start "Deleting old archives"
          find "$arch" -type d -name "*.xcarchive" -mtime +${BC_AGE_DAYS:-30} -exec rm -rf {} + 2>/dev/null
          spin_stop
          add_cleaned "$oldkb"; log "Removed $old archives (${oldkb}KB)"
          ok "Removed $(fmt_size "$oldkb") — $old old archives"
        fi
      fi
    fi
  fi

  ask_clean_dir "Clean iOS DeviceSupport? (Xcode regenerates on next device connect)" \
    "$HOME/Library/Developer/Xcode/iOS DeviceSupport" n
  local ds
  for ds in "watchOS DeviceSupport" "tvOS DeviceSupport" "xrOS DeviceSupport" "visionOS DeviceSupport"; do
    [ -d "$HOME/Library/Developer/Xcode/$ds" ] && \
      ask_clean_dir "Clean $ds?" "$HOME/Library/Developer/Xcode/$ds" n
  done

  ask_clean_dir "Clean simulator caches?" "$HOME/Library/Developer/CoreSimulator/Caches" y
  ask_clean_dir "Clean simulator temp?"   "$HOME/Library/Developer/CoreSimulator/Temp"   y

  if require_cmd xcrun; then
    xcrun simctl delete unavailable >/dev/null 2>&1
    log "Deleted unavailable simulator devices"

    _find_dup_runtimes
    local i sum=0
    for i in "${!XC_DUP_UUID[@]}"; do
      info "Duplicate runtime: ${XC_DUP_VER[$i]} build ${XC_DUP_INFO[$i]}"
    done
    if [ ${#XC_DUP_UUID[@]} -gt 0 ]; then
      for i in "${!XC_DUP_KB[@]}"; do sum=$((sum + XC_DUP_KB[$i])); done
      if ask "Remove ${#XC_DUP_UUID[@]} duplicate runtime(s), freeing $(fmt_size "$sum")?" y; then
        for i in "${!XC_DUP_UUID[@]}"; do
          if [ "$DRY_RUN" = "1" ]; then
            ok "DRY-RUN: would delete runtime ${XC_DUP_UUID[$i]}"
          else
            xcrun simctl runtime delete "${XC_DUP_UUID[$i]}" 2>/dev/null && \
              { ok "Deleted runtime ${XC_DUP_VER[$i]} (${XC_DUP_INFO[$i]})"; add_cleaned "${XC_DUP_KB[$i]}"; } || \
              err "Failed to delete ${XC_DUP_UUID[$i]}"
            log "Runtime delete ${XC_DUP_UUID[$i]}"
          fi
        done
      fi
    fi

    if ask "ERASE all simulator content (installed apps + data)?" n; then
      warn "This wipes every simulator back to factory state!"
      ask "Really erase ALL simulators? This cannot be undone" n && \
        { spin_start "Erasing simulators"; xcrun simctl erase all >/dev/null 2>&1; spin_stop
          ok "All simulators erased"; log "simctl erase all"; }
    fi
  fi
}
