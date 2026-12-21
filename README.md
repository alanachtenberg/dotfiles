# Install dotfiles

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/alanachtenberg/dotfiles/main/install.sh)"
```

For a headless Linux server, pass flags after the extra `--`.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/alanachtenberg/dotfiles/main/install.sh)" -- --headless --no-pause
```

The launcher installs Git if needed and clones `main` into `~/dotfiles` over HTTPS. No GitHub CLI or login is required. On macOS, finish installing Command Line Tools if prompted, then rerun the command. An existing checkout with a matching origin is used as-is, including local edits. Other directories are left untouched.

> **After installing on Fedora**, a full system reboot may be required for the new default shell to take effect. If new terminals still open Bash or lack Homebrew or Starship, reboot the machine. To start Zsh in the current terminal immediately, run `exec zsh -l`.

## Install from an existing checkout

Run **`./install.sh`** from the repository root. It selects Linux or macOS, installs dependencies and Homebrew packages, links your configuration, and installs mise runtimes.

| Command | What it does |
| --- | --- |
| `./install.sh --headless` | Install Linux tools without desktop apps, fonts, or Ghostty links |
| `./install.sh --skip-docker` | Skip Docker setup and LazyDocker on Linux or macOS. Combine with `--headless` on Linux. |
| `./install.sh --devcontainer` | Link configs and run mise if available (automatic in Codespaces) |
| `./install.sh --link-only` | Link configs with GNU Stow, optionally with `--headless` |
| `./install.sh --no-pause` | Skip the ten-second pauses between steps. Package and sudo prompts may still appear. |
| `./install.sh -h` | Show all options and examples |

`--devcontainer` and `--link-only` require GNU Stow on PATH and skip Homebrew.

---

## Machine-specific packages

To install extra packages on this machine, add them to `~/.Brewfile.local`.

```ruby
brew "glow"
```

Linux and macOS run this file after the shared and platform Brewfiles, including on headless Linux. The Docker and font exclusions still apply.

## Existing configuration files

- `~/.zshrc` — The installer backs up unique content to `~/.zshrc.backup.*` before linking. Move settings you want to keep into `~/.zshrc.local`.
- `~/.gitconfig` — The installer moves the file to `~/.gitconfig.local` so your settings stay active. If that file already exists, merge any settings you need from `~/.gitconfig.backup.*`.
