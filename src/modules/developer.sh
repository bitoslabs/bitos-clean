#!/bin/bash
# developer.sh — Homebrew, npm/yarn/pnpm, pip, CocoaPods, Go, Cargo, Docker,
#          Linux package managers, Windows package managers (report-only)

scan_developer() {
  TOTAL_KB=0
  local t=0 kb

  if require_cmd brew && [ "$PLATFORM" != "windows" ]; then
    kb=$(path_size "$(brew --cache 2>/dev/null)"); add_row "$kb" "Homebrew cache" "brew cleanup --prune=all" 1; t=$((t+kb))
  fi
  if require_cmd npm; then
    kb=$(path_size "$(npm config get cache 2>/dev/null)"); add_row "$kb" "npm cache" "npm cache" 1; t=$((t+kb))
  fi
  kb=$(path_size "$HOME/Library/Caches/Yarn")
  [ "$kb" -gt 0 ] && { add_row "$kb" "Yarn cache" "yarn cache" 1; t=$((t+kb)); }
  kb=$(path_size "$HOME/.cache/yarn")
  [ "$kb" -gt 0 ] && { add_row "$kb" "Yarn cache" "~/.cache/yarn" 1; t=$((t+kb)); }
  kb=$(path_size "$HOME/Library/Caches/pip")
  [ "$kb" -gt 0 ] && { add_row "$kb" "pip cache" "pip cache" 1; t=$((t+kb)); }
  kb=$(path_size "$HOME/.cache/pip")
  [ "$kb" -gt 0 ] && { add_row "$kb" "pip cache" "~/.cache/pip" 1; t=$((t+kb)); }
  kb=$(path_size "$HOME/Library/Caches/CocoaPods")
  [ "$kb" -gt 0 ] && { add_row "$kb" "CocoaPods cache" "re-fetches on pod install" 1; t=$((t+kb)); }
  kb=$(path_size "$HOME/.cargo/registry")
  [ "$kb" -gt 0 ] && { add_row "$kb" "Cargo registry" "~/.cargo/registry (re-downloads)" 0; t=$((t+kb)); }
  kb=$(path_size "$HOME/go/pkg/mod")
  [ "$kb" -gt 0 ] && { add_row "$kb" "Go module cache" "~/go/pkg/mod (re-downloads)" 0; t=$((t+kb)); }
  if require_cmd pnpm; then
    kb=$(path_size "$(pnpm store path 2>/dev/null)")
    [ "$kb" -gt 0 ] && { add_row "$kb" "pnpm store" "pnpm store prune" 1; t=$((t+kb)); }
  fi

  if require_cmd docker && docker info >/dev/null 2>&1; then
    note "Docker is running — reclaimable space (prune via menu 5):"
    docker system df 2>/dev/null | sed 's/^/    /'
  fi

  case "$PLATFORM" in
    linux|wsl)
      if require_cmd apt;        then note "apt cache: clean with 'sudo apt clean' (menu 5)"; fi
      if require_cmd dnf;        then note "dnf cache: clean with 'sudo dnf clean all' (menu 5)"; fi
      if require_cmd pacman;     then note "pacman cache: clean with 'sudo pacman -Sc' (menu 5)"; fi
      ;;
    windows)
      require_cmd winget && note "winget: use 'winget' to uninstall unused apps"
      require_cmd choco   && note "choco cache: clean with 'choco cache list/remove'"
      ;;
  esac

  TOTAL_KB=$t
}

safe_clean_developer() {
  if require_cmd brew && [ "$PLATFORM" != "windows" ]; then
    if [ "$DRY_RUN" = "1" ]; then
      ok "DRY-RUN: would run brew cleanup --prune=all + brew autoremove"
    else
      spin_start "Running brew cleanup"
      brew cleanup --prune=all >/dev/null 2>&1
      brew autoremove >/dev/null 2>&1
      spin_stop
      ok "Homebrew cleaned (cache + unused dependencies)"
      log "brew cleanup --prune=all; brew autoremove"
    fi
  fi
  clean_contents "$HOME/Library/Caches/pip"       "pip cache"
  clean_contents "$HOME/.cache/pip"               "pip cache"
  clean_contents "$HOME/Library/Caches/CocoaPods" "CocoaPods cache"
  if require_cmd npm; then
    local nd; nd=$(npm config get cache 2>/dev/null)
    [ -n "$nd" ] && clean_contents "$nd" "npm cache"
  fi
  if require_cmd pnpm && [ "$DRY_RUN" != "1" ]; then
    pnpm store prune >/dev/null 2>&1 && ok "pnpm store pruned"
  fi
}

clean_developer() {
  if require_cmd brew && [ "$PLATFORM" != "windows" ]; then
    if ask "Run 'brew cleanup --prune=all' + 'brew autoremove'?" y; then
      if [ "$DRY_RUN" = "1" ]; then
        ok "DRY-RUN: would run brew cleanup + autoremove"
      else
        spin_start "Running brew cleanup"
        brew cleanup --prune=all 2>/dev/null | tail -3
        brew autoremove 2>/dev/null | tail -3
        spin_stop
        ok "Homebrew cleaned"
        log "brew cleanup + autoremove"
      fi
    fi
  fi

  if require_cmd npm; then
    local nd; nd=$(npm config get cache 2>/dev/null)
    [ -n "$nd" ] && ask_clean_dir "Clean npm cache?" "$nd" y
  fi
  ask_clean_dir "Clean pip cache?"       "$HOME/Library/Caches/pip"       y
  ask_clean_dir "Clean pip cache?"       "$HOME/.cache/pip"               y
  ask_clean_dir "Clean CocoaPods cache?" "$HOME/Library/Caches/CocoaPods" y
  ask_clean_dir "Clean Yarn cache?"      "$HOME/Library/Caches/Yarn"      y
  ask_clean_dir "Clean Yarn cache?"      "$HOME/.cache/yarn"              y

  if require_cmd go && [ -d "$HOME/go/pkg/mod" ]; then
    ask_clean_dir "Clean Go module cache? (large re-download)" "$HOME/go/pkg/mod" n
  fi
  ask_clean_dir "Clean Cargo registry? (re-downloads on build)" "$HOME/.cargo/registry" n

  if require_cmd docker && docker info >/dev/null 2>&1; then
    docker system df 2>/dev/null | sed 's/^/    /'
    if ask "Run 'docker system prune' (stopped containers, dangling images)?" n; then
      if [ "$DRY_RUN" = "1" ]; then
        ok "DRY-RUN: would run docker system prune -f"
      else
        spin_start "Pruning Docker"
        docker system prune -f 2>/dev/null | tail -2
        spin_stop
        ok "Docker pruned"; log "docker system prune -f"
      fi
    fi
  fi

  case "$PLATFORM" in
    linux|wsl)
      if require_cmd apt && ask "Run 'sudo apt clean' (package cache)?" n; then
        if sudo -n apt clean >/dev/null 2>&1; then ok "apt cache cleaned"; log "apt clean"
        else warn "Needs sudo — run manually: sudo apt clean"; fi
      fi
      if require_cmd dnf && ask "Run 'sudo dnf clean all'?" n; then
        if sudo -n dnf clean all >/dev/null 2>&1; then ok "dnf cache cleaned"; log "dnf clean all"
        else warn "Needs sudo — run manually: sudo dnf clean all"; fi
      fi
      if require_cmd pacman && ask "Run 'sudo pacman -Sc' (old packages)?" n; then
        if sudo -n pacman -Sc --noconfirm >/dev/null 2>&1; then ok "pacman cache cleaned"; log "pacman -Sc"
        else warn "Needs sudo — run manually: sudo pacman -Sc"; fi
      fi
      ;;
  esac
}
