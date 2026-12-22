#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Set up Linux environment (Fedora dnf5 or Debian/Ubuntu apt).

Also installs packages from ~/.Brewfile.local if present.

Options:
  --skip-docker  Skip Docker installation and configuration
  --tailscale  Install Tailscale without signing in
  --headless   Skip desktop/GUI packages, fonts, and Ghostty config
  --no-pause   Skip interactive pauses between steps (same as PAUSE_TIMEOUT=0)
  -h, --help   Show this help message
EOF
}

SKIP_DOCKER=0
TAILSCALE=0
HEADLESS="${HEADLESS:-0}"
case "$HEADLESS" in
  1|true|TRUE|yes|YES) HEADLESS=1 ;;
  *) HEADLESS=0 ;;
esac

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --skip-docker) SKIP_DOCKER=1; shift ;;
      --tailscale) TAILSCALE=1; shift ;;
      --headless)
        HEADLESS=1
        shift
        ;;
      --no-pause)
        PAUSE_TIMEOUT=0
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        echo "⚠️  Unknown option: $1" >&2
        usage >&2
        exit 1
        ;;
    esac
  done
}

pause_step() {
  local message="${1:-the next step}"
  local timeout="${PAUSE_TIMEOUT:-10}"

  if (( timeout <= 0 )) || [[ -n "${CI:-}" ]]; then
    return 0
  fi

  echo ""
  echo "⏸️  Pausing ${timeout}s before ${message}. Press Enter to continue now, or Ctrl+C to cancel..."
  if [[ -t 0 ]]; then
    read -r -t "$timeout" || true
  else
    sleep "$timeout"
  fi
  echo ""
}

detect_pkg_manager() {
  if command -v dnf &>/dev/null; then
    echo "dnf"
  elif command -v apt-get &>/dev/null; then
    echo "apt"
  else
    echo ""
  fi
}

parse_args "$@"

SUBSCRIPT_ARGS=()
if (( HEADLESS )); then
  SUBSCRIPT_ARGS+=(--headless)
  echo "🐧 Setting up Linux environment (headless)..."
else
  echo "🐧 Setting up Linux environment..."
fi
cd "$(dirname "$0")/.."

PKG_MANAGER="$(detect_pkg_manager)"
if [[ -z "$PKG_MANAGER" ]]; then
  echo "⚠️  Unsupported Linux distribution: neither dnf nor apt-get was found."
  exit 1
fi

# 1. Install system prerequisites for Linuxbrew, Zsh & Stow
case "$PKG_MANAGER" in
  dnf)
    source ./scripts/lib/fedora.sh
    install_fedora_deps "$HEADLESS"
    ;;
  apt)
    source ./scripts/lib/debian.sh
    if (( ! SKIP_DOCKER )); then
      source ./scripts/lib/docker-apt.sh
      release=$(apt_release)
      read -r distro suite <<< "$release"
      sync_docker_source refresh "$distro" "$suite"
    fi
    install_debian_deps "$HEADLESS"
    ;;
esac

pause_step "Step 2: Homebrew setup"

# 2. Ensure Homebrew (Linuxbrew) is installed & loaded
echo "🍺 Checking Homebrew..."
if command -v brew &>/dev/null; then
  echo "✅ Homebrew is already installed: $(brew --version 2>/dev/null | head -n 1)"
elif [[ -f "/home/linuxbrew/.linuxbrew/bin/brew" ]]; then
  echo "📦 Loading Homebrew environment..."
  eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
  echo "✅ Homebrew loaded."
else
  echo "📦 Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi

pause_step "Step 3: Running brew bundle"

# 3. Install packages via Homebrew bundle
source ./scripts/lib/brew-bundle.sh
install_brew_bundles linux "$SKIP_DOCKER" "$HEADLESS"

pause_step "Step 4: Symlinking configuration files"

# 4. Symlink configuration files
./scripts/link-dotfiles.sh ${SUBSCRIPT_ARGS[@]+"${SUBSCRIPT_ARGS[@]}"}

pause_step "Step 5: Configuring default shell to zsh"

# Configure the shell before unrelated runtime or app installs can fail.
target_user=$(id -un)
zsh_bin=$(PATH=/usr/bin:/bin command -v zsh)
login_shell() {
  getent passwd "$target_user" | cut -d: -f7
}

if [[ ! "$(login_shell)" -ef "$zsh_bin" ]]; then
  if ! grep -Fxq "$zsh_bin" /etc/shells; then
    echo "$zsh_bin" | sudo tee -a /etc/shells >/dev/null
  fi
  if usermod_bin=$(PATH="$PATH:/usr/sbin:/sbin" command -v usermod); then
    sudo "$usermod_bin" -s "$zsh_bin" "$target_user"
  elif command -v chsh >/dev/null; then
    chsh -s "$zsh_bin" "$target_user"
  fi
  if [[ ! "$(login_shell)" -ef "$zsh_bin" ]]; then
    echo "Could not set the login shell. Run: sudo usermod -s $zsh_bin $target_user" >&2
    exit 1
  fi
fi
echo "✅ Login shell for $target_user is $(login_shell)."

pause_step "Step 6: Installing default runtimes via mise"

# 6. Install default runtimes via mise (Node LTS, pnpm, Python)
if command -v mise &>/dev/null; then
  echo "📦 Installing default runtimes via mise..."
  mise install
else
  echo "ℹ️  mise is not installed or not in PATH; skipping runtime installation."
fi

pause_step "Step 7: Installing Linux apps & packages"

# 7. Install Linux apps & packages (via dnf or apt)
echo "📦 Installing Linux apps & packages via ${PKG_MANAGER}..."
if (( SKIP_DOCKER )); then SUBSCRIPT_ARGS+=(--skip-docker); fi
./scripts/install-linux-apps.sh ${SUBSCRIPT_ARGS[@]+"${SUBSCRIPT_ARGS[@]}"}

source ./scripts/lib/remote-tools.sh
install_herdr_core
if (( TAILSCALE )); then install_tailscale; fi

echo "✅ Linux setup complete! Run exec zsh -l to start Zsh in this terminal."
echo "Log out and back in to refresh your session. On Fedora, a full reboot may be required for new terminals to use Zsh."
