# Installing BitOS Clean

Works on **macOS**, **Linux**, **WSL**, and **Windows** (via Git Bash).
Pure bash — the only runtime requirement is `bash` itself
(Windows: install [Git Bash](https://git-scm.com), which bundles it).

> The commands below assume the repository lives at
> `github.com/bitos-space/bitos-clean`. If you host it under a different
> owner, replace `bitos-space` accordingly.

---

## Homebrew (macOS & Linux)

```bash
brew install bitos-space/tap/bitos-clean
```

or, equivalently:

```bash
brew tap bitos-space/tap
brew install bitos-clean
```

Upgrading:

```bash
brew upgrade bitos-clean
```

> **Tap setup (repo maintainers):** create a repository named
> `homebrew-tap` under the same GitHub owner, with
> `Formula/bitos-clean.rb` in it (copy from [Formula/](../Formula/)).
> The Release workflow ([scripts/bump-tap.sh](../scripts/bump-tap.sh))
> updates the formula automatically on every `v*.*.*` tag when you
> configure the `HOMEBREW_TAP_REPO` variable + `HOMEBREW_TAP_TOKEN`
> secret — see [.github/workflows/release.yml](../.github/workflows/release.yml).

## One-liner (macOS, Linux, WSL)

```bash
curl -fsSL https://raw.githubusercontent.com/bitos-space/bitos-clean/main/install.sh | bash
```

Puts `bitos-clean` on your PATH (`~/.local/bin` unless another writable
bin dir is found). To install from a different fork/owner:

```bash
curl -fsSL https://raw.githubusercontent.com/bitos-space/bitos-clean/main/install.sh | BC_REPO=you/bitos-clean bash
```

## Windows

**Requires Git Bash** ([git-scm.com](https://git-scm.com)) — install it
first, then run the same one-liner **inside Git Bash**:

```bash
curl -fsSL https://raw.githubusercontent.com/bitos-space/bitos-clean/main/install.sh | bash
```

Alternative: download/clone the repo and double-click
**`bitos-clean.bat`** (it finds Git Bash automatically).

Scoop / winget manifests are not published yet — Git Bash is the
supported path on Windows.

## From source (any platform)

```bash
git clone https://github.com/bitos-space/bitos-clean.git
cd bitos-clean
./install.sh
```

Or run it straight from the checkout without installing:

```bash
./bitos-clean.sh
```

## Verify the installation

```bash
bitos-clean --version
bitos-clean --help
```

## Uninstall

```bash
./uninstall.sh              # if installed via install.sh / one-liner (run from the repo)
brew uninstall bitos-clean  # if installed via Homebrew
```

Or simply remove the symlink yourself: `rm ~/.local/bin/bitos-clean`.
