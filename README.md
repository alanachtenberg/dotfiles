# Cross-Platform Dotfiles (macOS, Linux & Dev Containers)

Clean, automated configuration for macOS, Linux, and Dev Containers using **Homebrew**, **GNU Stow**, and **Zsh**.

## Included Tools & Stack
- **Shell**: Zsh + [Starship](https://starship.rs/) prompt + [Atuin](https://atuin.sh/) (history) + [Zoxide](https://github.com/ajeetdsouza/zoxide) (smart jump) + [Fzf](https://github.com/junegunn/fzf)
- **Zsh Plugins**: `zsh-autosuggestions` & `zsh-syntax-highlighting`
- **Modern CLI**: `bat`, `eza`, `fd`, `ripgrep`, `dust`, `jq`, `tlrc` (`tldr`)
- **Git**: `gh`, `lazygit`, `git-delta`
- **Workflow & Environment**: `mise` (polyglot runtimes: Node.js LTS, pnpm, Python), `docker`, `btop` (monitoring), `lazydocker`, `micro`, `neovim`, `stow`

> 💡 *For keybindings, fuzzy search shortcuts, and aliases, see **[SHORTCUTS.md](SHORTCUTS.md)**.*

---

## One-Command Setup

On a fresh Fedora, Debian/Ubuntu, or macOS machine, run this as your regular user with Bash, curl, and administrator access.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/alanachtenberg/dotfiles/main/install.sh)"
```

For a headless Linux server, pass flags after the extra `--`.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/alanachtenberg/dotfiles/main/install.sh)" -- --headless --no-pause
```

The launcher installs Git if needed and clones `main` into `~/dotfiles` over HTTPS. No GitHub CLI or login is required. On macOS, finish installing Command Line Tools if prompted, then rerun the command. An existing checkout with a matching origin is used as-is, including local edits. Other directories are left untouched.

### Already in the checkout?

Run **`./install.sh`** from the repository root. It selects Linux or macOS, installs dependencies and Homebrew packages, links your configuration, and installs mise runtimes. See [manual Linux setup](MANUAL_INSTALLS_LINUX.md) for additional apps.

| Command | What it does |
| --- | --- |
| `./install.sh --headless` | Install Linux tools without desktop apps, fonts, or Ghostty links |
| `./install.sh --devcontainer` | Link configs and run mise if available (automatic in Codespaces) |
| `./install.sh --link-only` | Link configs with GNU Stow, optionally with `--headless` |
| `./install.sh --no-pause` | Skip the ten-second pauses between steps. Package and sudo prompts may still appear. |

The two lightweight modes require GNU Stow on PATH. Run `./install.sh --help` for options. Individual scripts under `scripts/` can also run directly.

---

## Private / Work Secrets & Identity

Do not commit corporate credentials, private API keys, or personal emails to this public repo.

### 1. Shell Secrets (`~/.zshrc.local`)
Keep all private tokens, API keys, and corporate paths in `~/.zshrc.local`. It is automatically sourced by `~/.zshrc` and excluded from Git.

### 2. Git Identity (`~/.gitconfig.local`)

The linker creates missing config directories and links individual files. It moves an existing regular `~/.gitconfig` to `~/.gitconfig.local` so your settings remain active. If the local file already exists, the linker keeps it and saves the old config as `~/.gitconfig.backup.*`. Merge any settings you want to keep from that backup into `~/.gitconfig.local`.

To set your name and email on each machine without committing it to the repo:
```gitconfig
# ~/.gitconfig.local
[user]
  name = Your Name
  email = your.email@example.com
```
This file is automatically included by `~/.gitconfig` and ignored globally.

---

## Testing (Fedora Container)

To verify both the headless and full Linux install flows (plus idempotency) in a clean `fedora:45` container without touching your host:
```bash
sudo ./tests/test-fedora.sh
```
*Runs `./install.sh --headless --no-pause`, asserts headless state, then runs `./install.sh --no-pause` in the same container and asserts full desktop state. Pass `headless` or `full` to test a single mode, or set `FEDORA_IMAGE=fedora:46` / `CONTAINER_ENGINE=podman` to override defaults.*
