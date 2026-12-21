#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Set up Linux environment (Fedora dnf5 or Debian/Ubuntu apt).

Also installs packages from ~/.Brewfile.local if present.

Options:
  --skip-docker  Skip Docker installation and configuration
  --headless   Skip desktop/GUI packages, fonts, and Ghostty config
  --no-pause   Skip interactive pauses between steps (same as PAUSE_TIMEOUT=0)
  -h, --help   Show this help message
EOF
}

SKIP_DOCKER=0
HEADLESS="${HEADLESS:-0}"
case "$HEADLESS" in
  1|true|TRUE|yes|YES) HEADLESS=1 ;;
  *) HEADLESS=0 ;;
esac

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --skip-docker) SKIP_DOCKER=1; shift ;;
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

install_fedora_deps() {
  echo "📦 Installing system dependencies via dnf (Fedora)..."
  sudo dnf group install -y development-tools c-development

  local pkgs=(
    procps-ng
    curl
    file
    git
    zsh
    stow
    unzip
    dnf5-plugins
  )
  if (( ! HEADLESS )); then
    pkgs+=(wl-clipboard fontconfig)
  fi
  sudo dnf install -y "${pkgs[@]}"
}

install_debian_deps() {
  echo "📦 Installing system dependencies via apt (Debian/Ubuntu)..."
  if (( ! SKIP_DOCKER )); then
    source ./scripts/docker-apt.sh
    docker_apt_release
    sync_docker_source refresh
  fi
  sudo apt-get update

  local pkgs=(
    build-essential
    ca-certificates
    procps
    curl
    file
    git
    zsh
    stow
    unzip
  )
  if (( ! HEADLESS )); then
    pkgs+=(fontconfig)
  fi
  sudo apt-get install -y "${pkgs[@]}"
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
    install_fedora_deps
    ;;
  apt)
    install_debian_deps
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
source ./scripts/brew-bundle.sh
install_brew_bundles linux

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

echo "✅ Linux setup complete! Run exec zsh -l now. Log out of your desktop and back in to refresh the session."
