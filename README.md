# BitOS Clean 🧹

**A clean, simple macOS maintenance and optimization toolkit — for your terminal.**

Pure bash, zero dependencies, no sudo. Scans, shows sizes, asks before
deleting, and logs every removal.

> A [bitos.space](https://bitos.space) project · MIT licensed ·
> cross-platform: macOS · Linux · WSL · Windows (Git Bash)

## Quick start

```bash
./bitos-clean.sh              # interactive menu (repo checkout)
```

Or double-click **`bitos-clean.command`** in Finder (macOS) /
run **`bitos-clean.bat`** (Windows, needs Git Bash).

### Install as a CLI

```bash
./install.sh                  # puts `bitos-clean` on your PATH
bitos-clean                   # now works from anywhere
```

## Commands

| Command | What it does |
|---|---|
| `bitos-clean` | Interactive menu |
| `bitos-clean --scan` | Smart scan — report only, **deletes nothing** |
| `bitos-clean --clean xcode` | Clean one module (interactive confirms) |
| `bitos-clean --clean all --yes` | Non-interactive, accept safe defaults |
| `bitos-clean --dry-run --clean all` | Show what *would* be deleted |
| `bitos-clean --help` | Full help |

## Modules

| Module | Covers |
|---|---|
| **system** | Caches, logs, trash, DNS flush |
| **xcode** | DerivedData, simulators, duplicate runtimes *(macOS)* |
| **android** | Gradle caches, project build dirs |
| **developer** | brew, npm/pnpm/pip, Go, Cargo, Docker, apt/dnf |
| **extras** | Backups, VMs, `node_modules`, old installers |
| **disk** | Usage report + large-file finder *(menu only)* |

Details per module: [docs/MODULES.md](docs/MODULES.md)

## Safety

- Everything runs **user-level** — no sudo except opt-in DNS flush.
- Nothing is deleted without confirmation; defaults are conservative.
- Deletion is refused for any path outside `$HOME`.
- `--dry-run` shows exactly what would happen.
- Every action is logged to `logs/bitos-clean-<timestamp>.log`.
- Everything cleaned is regenerable (rebuild / re-download).

Full policy: [docs/SAFETY.md](docs/SAFETY.md)

## Configuration (optional)

`~/.bitos-clean.conf` — overrides [src/config/defaults.conf](src/config/defaults.conf):

```bash
PROJECT_ROOTS="~/Projects ~/work"   # extra dirs to scan for project junk
CLEAN_AGE_DAYS=30                   # age threshold for old files
```

## Project structure

```
bitos-clean/
├── README.md
├── LICENSE               # MIT
├── install.sh            # put `bitos-clean` on PATH
├── uninstall.sh
├── bitos-clean.sh        # dev launcher (repo checkout)
├── bitos-clean.command   # macOS Finder launcher
├── bitos-clean.bat       # Windows launcher (Git Bash)
├── bin/
│   └── bitos-clean       # CLI entry point
├── src/
│   ├── core/
│   │   ├── ui.sh         # colors, banner, spinner, tables
│   │   ├── logger.sh     # file logging + session summary
│   │   ├── safe_delete.sh# guarded deletion engine
│   │   └── platform.sh   # OS detection, paths, config
│   ├── modules/
│   │   ├── system.sh
│   │   ├── xcode.sh
│   │   ├── android.sh
│   │   ├── developer.sh
│   │   ├── extras.sh
│   │   └── disk.sh
│   └── config/
│       └── defaults.conf # bundled defaults
├── tests/
│   └── test_core.sh      # run: ./tests/test_core.sh
├── docs/
│   ├── MODULES.md
│   └── SAFETY.md
└── logs/                 # session logs (gitignored)
```

## Development

```bash
./tests/test_core.sh         # unit tests (safe — no deletions)
bash -n bin/bitos-clean      # syntax check
./bitos-clean.sh --dry-run --clean all   # try everything safely
```

## License

[MIT](LICENSE) © 2026 [bitos.space](https://bitos.space)
