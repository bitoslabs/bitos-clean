#!/bin/bash
# system.sh — user caches, logs, trash, platform junk (macOS/Linux/Windows)

scan_system() {
  TOTAL_KB=0
  local t=0 kb

  kb=$(path_size "$P_USER_CACHE"); add_row "$kb" "User caches/tmp" "$P_USER_CACHE" 1; t=$((t+kb))
  kb=$(path_size "$P_USER_LOGS");   add_row "$kb" "User logs"      "$P_USER_LOGS"   1; t=$((t+kb))

  case "$PLATFORM" in
    macos)
      kb=$(path_size "$P_TRASH"); add_row "$kb" "Trash" "~/.Trash" 1; t=$((t+kb))
      local ds=$(find "$HOME" -name ".DS_Store" -not -path "*/Library/*" 2>/dev/null | wc -l | tr -d ' ')
      [ "${ds:-0}" -gt 0 ] && note "$ds .DS_Store files (hidden desktop clutter)"
      ;;
    linux|wsl)
      kb=$(path_size "$P_TRASH"); add_row "$kb" "Trash" "~/.local/share/Trash" 1; t=$((t+kb))
      command -v journalctl >/dev/null 2>&1 && \
        note "systemd journal: vacuum with 'sudo journalctl --vacuum-time=7d' (menu 2)"
      ;;
    windows)
      note "Recycle Bin — emptied via PowerShell in menu 2"
      kb=$(path_size "$HOME/AppData/Local/Microsoft/Windows/INetCache")
      [ "$kb" -gt 0 ] && add_row "$kb" "INetCache (IE/legacy)" "…/INetCache" 1
      ;;
  esac

  TOTAL_KB=$t
  [ "$t" -gt 0 ] || true
}

safe_clean_system() {
  clean_contents "$P_USER_CACHE" "user caches"
  clean_contents "$P_USER_LOGS"  "user logs"
  case "$PLATFORM" in
    macos)
      clean_contents "$P_TRASH" "Trash"
      command -v qlmanage >/dev/null 2>&1 && qlmanage -r cache >/dev/null 2>&1
      log "QuickLook thumbnail cache reset"
      ;;
    linux|wsl)
      [ -n "$P_TRASH" ] && clean_contents "$P_TRASH" "Trash"
      ;;
    windows) ;;  # Recycle Bin is opt-in (needs PowerShell)
  esac
}

clean_system() {
  ask_clean_dir "Clean user caches? (apps rebuild them — close running apps first)" \
    "$P_USER_CACHE" y
  ask_clean_dir "Clean user logs?" "$P_USER_LOGS" y

  case "$PLATFORM" in
    macos)
      ask_clean_dir "Empty Trash?" "$P_TRASH" y
      if ask "Delete stray .DS_Store files (home scan can be slow)?" n; then
        spin_start "Deleting .DS_Store files"
        local n
        n=$(find "$HOME" -name ".DS_Store" -not -path "*/Library/*" 2>/dev/null -delete -print | wc -l | tr -d ' ')
        spin_stop
        CLEANED_ITEMS=$((CLEANED_ITEMS+1))
        ok "Deleted $n .DS_Store files"; log "Deleted $n .DS_Store files"
      fi
      ;;
    linux|wsl)
      ask_clean_dir "Empty Trash?" "$P_TRASH" y
      if ask "Vacuum systemd journal to 7 days? (needs sudo)" n; then
        if sudo -n journalctl --vacuum-time=7d >/dev/null 2>&1; then
          ok "Journal vacuumed"; log "journalctl --vacuum-time=7d"
        else
          warn "Needs sudo — run manually:"; echo "    sudo journalctl --vacuum-time=7d"
        fi
      fi
      ;;
    windows)
      if require_cmd powershell.exe && ask "Empty Recycle Bin via PowerShell?" y; then
        spin_start "Emptying Recycle Bin"
        powershell.exe -NoProfile -Command "Clear-RecycleBin -Force -ErrorAction SilentlyContinue" >/dev/null 2>&1
        spin_stop
        ok "Recycle Bin emptied"; log "Clear-RecycleBin"
      fi
      ;;
  esac

  # DNS flush — every platform, opt-in
  if ask "Flush DNS cache?" n; then
    local cmd; cmd=$(dns_flush_cmd)
    case "$PLATFORM" in
      windows) $cmd >/dev/null 2>&1 && ok "DNS cache flushed" || { warn "Failed: $cmd"; } ;;
      *)
        if sudo -n sh -c "$cmd" >/dev/null 2>&1; then
          ok "DNS cache flushed"; log "DNS flush"
        else
          warn "Needs sudo — run manually:"; echo "    $cmd"
        fi ;;
    esac
  fi
}
