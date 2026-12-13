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

> 🔄 **Idempotent Setup**: All installation scripts (`install-macos.sh`, `install-linux.sh`, `install-linux-headless.sh`, `install.sh`, and `link-dotfiles.sh`) are fully idempotent. Re-running them at any time safely updates packages, restows symlinks, and refreshes runtimes without duplicates or errors.
>
> ⏱️ **Interactive Step Pauses**: Root installation scripts pause for 10 seconds before each subsequent step. You can press `Enter` to continue immediately, or press `Ctrl+C` to abort if an error or warning occurred in the previous step. Pass `--no-pause` (or set `PAUSE_TIMEOUT=0`) to run non-interactively without pauses.

Clone the repository to `~/dotfiles`:
```bash
git clone https://github.com/<your-username>/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

### On macOS
```bash
chmod +x install-macos.sh
./install-macos.sh
```
*Installs Homebrew (if needed), CLI tools & cross-platform casks via `Brewfile`, macOS-only GUI apps via `Brewfile.macos`, and links dotfiles.*

### On Linux (Fedora & Debian/Ubuntu)
On a fresh Fedora install, make sure `git` is installed first (`sudo dnf install -y git`). Then:
```bash
chmod +x install-linux.sh
./install-linux.sh
```
*Auto-detects `dnf` (Fedora) or `apt` (Debian/Ubuntu) to install build dependencies, Homebrew, CLI tools via `Brewfile`, apps & Docker (`install-linux-apps.sh`), symlinks via Stow, and sets Zsh as the default shell. For manual setups (e.g. JetBrains Toolbox), see [MANUAL_INSTALLS_LINUX.md](MANUAL_INSTALLS_LINUX.md).*

#### Headless / Remote Dev Server
To skip desktop/GUI packages, fonts, and Ghostty config while keeping the CLI stack, AI CLIs, `mise`, and Docker:
```bash
chmod +x install-linux-headless.sh
./install-linux-headless.sh
```
*Wraps `./install-linux.sh --headless` and forwards extra flags (e.g. `./install-linux-headless.sh --no-pause` for container init or automated provisioning).*

### In Dev Containers / Codespaces
GitHub Codespaces automatically runs `install.sh` upon container creation. To run manually:
```bash
chmod +x install.sh
./install.sh
```
*Symlinks your dotfiles into `$HOME` via `link-dotfiles.sh` and runs `mise install` if available. (To strictly symlink configs without running tools, run `./link-dotfiles.sh`).*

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
*Runs `./install-linux-headless.sh --no-pause`, asserts headless state, then runs `./install-linux.sh --no-pause` in the same container and asserts full desktop state. Pass `headless` or `full` to test a single mode, or set `FEDORA_IMAGE=fedora:46` / `CONTAINER_ENGINE=podman` to override defaults.*
