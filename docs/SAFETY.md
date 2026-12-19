# Safety model

BitOS Clean is deliberately conservative. It cleans your machine, so the
default answer is always **"don't delete unless the user agreed"**.

## Rules

1. **User-level only.** No `sudo` anywhere except opt-in actions
   (DNS flush, journal vacuum, Time Machine local snapshots) — each asks
   explicitly and defaults to *No*.
2. **Confirmation first.** Nothing is deleted without an interactive
   confirmation (or `--yes` / `AUTO_YES` when you explicitly opt in).
3. **`$HOME` jail.** Deletion is refused for any path outside your home
   directory — see `is_safe_path()` in `src/core/safe_delete.sh`.
   `/etc`, `/usr`, and bare `$HOME` itself are all rejected.
4. **Dry-run.** `--dry-run` shows exactly what *would* be deleted and
   touches nothing.
5. **Full audit trail.** Every session and every deletion is logged to
   `logs/bitos-clean-<timestamp>.log`.
6. **Regenerable only.** Everything cleaned is re-creatable: Xcode rebuilds
   DerivedData, Gradle/npm/pip/brew re-download, simulators re-download
   runtimes. The only semi-permanent items — archives older than 30 days and
   duplicate simulator runtimes — require explicit confirmation.

## What is deliberately NOT touched

- Simulator system images, Android platforms/SDKs/NDK, AVDs
  (unless erased via the explicit opt-in in the Xcode module).
- Homebrew *packages* — only its downloads cache.
- Docker *volumes* — only `docker system prune` (dangling layers), opt-in.
- Anything outside `$HOME`.

## If something goes wrong

Check the newest file in `logs/` — it lists every path that was removed and
when. Then see [MODULES.md](MODULES.md) for what each module cleans and how
to regenerate it.
