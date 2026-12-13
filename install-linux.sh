#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Set up Linux environment (Fedora dnf5 or Debian/Ubuntu apt).

Options:
  --headless   Skip desktop/GUI packages, fonts, and Ghostty config
  --no-pause   Skip interactive pauses between steps (same as PAUSE_TIMEOUT=0)
  -h, --help   Show this help message
EOF
}

HEADLESS="${HEADLESS:-0}"
case "$HEADLESS" in
  1|true|TRUE|yes|YES) HEADLESS=1 ;;
  *) HEADLESS=0 ;;
esac

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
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
cd "$(dirname "$0")"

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
echo "📦 Running brew bundle..."
if (( HEADLESS )); then
  HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:+${HOMEBREW_BUNDLE_CASK_SKIP} }font-jetbrains-mono-nerd-font" \
    brew bundle --file="./Brewfile"
else
  brew bundle --file="./Brewfile"
fi

pause_step "Step 4: Symlinking configuration files"

# 4. Symlink configuration files
chmod +x ./link-dotfiles.sh
./link-dotfiles.sh ${SUBSCRIPT_ARGS[@]+"${SUBSCRIPT_ARGS[@]}"}

pause_step "Step 5: Installing default runtimes via mise"

# 5. Install default runtimes via mise (Node LTS, pnpm, Python)
if command -v mise &>/dev/null; then
  echo "📦 Installing default runtimes via mise..."
  mise install
else
  echo "ℹ️  mise is not installed or not in PATH; skipping runtime installation."
fi

pause_step "Step 6: Installing Linux apps & packages"

# 6. Install Linux apps & packages (via dnf or apt)
if [[ -f "./install-linux-apps.sh" ]]; then
  echo "📦 Installing Linux apps & packages via ${PKG_MANAGER}..."
  chmod +x ./install-linux-apps.sh
  ./install-linux-apps.sh ${SUBSCRIPT_ARGS[@]+"${SUBSCRIPT_ARGS[@]}"} || echo "⚠️  Some apps/packages could not be installed automatically; re-run ./install-linux-apps.sh manually if needed."
else
  echo "ℹ️  install-linux-apps.sh not found; skipping Linux apps & packages."
fi

pause_step "Step 7: Configuring default shell to zsh"

# 7. Set default shell to Zsh if not already configured in user database
TARGET_USER="${USER:-$(id -un)}"
USER_LOGIN_SHELL="$(getent passwd "$TARGET_USER" 2>/dev/null | cut -d: -f7 || true)"
if [[ -z "$USER_LOGIN_SHELL" ]]; then
  USER_LOGIN_SHELL="${SHELL:-}"
fi

if [[ "$(basename "${USER_LOGIN_SHELL:-}")" != "zsh" ]]; then
  echo "🐚 Setting default shell to zsh..."
  ZSH_BIN="$(command -v zsh || true)"
  if [[ -z "$ZSH_BIN" ]]; then
    echo "⚠️  zsh not found in PATH; skipping default shell change."
  else
    if ! grep -q -F -x "$ZSH_BIN" /etc/shells 2>/dev/null; then
      echo "$ZSH_BIN" | sudo tee -a /etc/shells >/dev/null
    fi
    if PATH="$PATH:/usr/sbin:/sbin" command -v usermod &>/dev/null; then
      if sudo usermod -s "$ZSH_BIN" "$TARGET_USER"; then
        echo "✅ Default shell changed to $ZSH_BIN."
      else
        echo "⚠️  Failed to change default shell via usermod. Run manually: sudo usermod -s $ZSH_BIN $TARGET_USER"
      fi
    elif command -v chsh &>/dev/null; then
      if chsh -s "$ZSH_BIN" "$TARGET_USER"; then
        echo "✅ Default shell changed to $ZSH_BIN."
      else
        echo "⚠️  Failed to change default shell via chsh. Run manually: chsh -s $ZSH_BIN"
      fi
    else
      echo "⚠️  Neither usermod nor chsh found; set your login shell manually to $ZSH_BIN."
    fi
  fi
else
  echo "✅ Default shell is already configured to zsh ($USER_LOGIN_SHELL)."
fi

echo ""
echo "✅ Linux setup complete! Restart your terminal or run: exec zsh"
