#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Install Linux apps and system packages (Ghostty, Docker) via dnf or apt.

Options:
  --skip-docker  Skip Docker installation and configuration
  --headless   Skip desktop/GUI apps (Ghostty, JetBrains Toolbox notice)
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

detect_pkg_manager() {
  if command -v dnf &>/dev/null; then
    echo "dnf"
  elif command -v apt-get &>/dev/null; then
    echo "apt"
  else
    echo ""
  fi
}

configure_docker_linux() {
  if [[ -d /run/systemd/system ]] && command -v systemctl &>/dev/null && systemctl list-unit-files docker.service &>/dev/null; then
    if ! systemctl is-active --quiet docker; then
      echo "🐳 Enabling and starting docker.service..."
      sudo systemctl enable --now docker
    elif ! systemctl is-enabled --quiet docker; then
      sudo systemctl enable docker
    fi
  fi

  local target_user="${USER:-$(id -un)}"
  if ! getent group docker &>/dev/null; then
    sudo groupadd docker
  fi
  if [[ " $(id -nG "$target_user") " != *" docker "* ]]; then
    echo "👤 Adding ${target_user} to the docker group (log out and back in to take effect)..."
    sudo usermod -aG docker "$target_user"
  fi
}

parse_args "$@"

if (( HEADLESS )); then
  echo "🐧 Installing Linux packages (headless)..."
else
  echo "🐧 Installing Linux apps & packages..."
fi
cd "$(dirname "$0")/.."

PKG_MANAGER="$(detect_pkg_manager)"
if [[ -z "$PKG_MANAGER" ]]; then
  echo "⚠️  Unsupported Linux distribution: neither dnf nor apt-get was found."
  exit 1
fi

if [[ "$PKG_MANAGER" == dnf ]]; then
  source ./scripts/lib/fedora.sh
else
  source ./scripts/lib/debian.sh
  release=$(apt_release)
  read -r distro suite <<< "$release"
  if (( ! SKIP_DOCKER )); then
    source ./scripts/lib/docker-apt.sh
    sync_docker_source refresh "$distro" "$suite"
  fi
fi

# ==============================================================================
# 1. Terminal: Ghostty
# ==============================================================================
if (( HEADLESS )); then
  echo "ℹ️  Headless mode: skipping Ghostty."
else
  case "$PKG_MANAGER" in
    dnf)
      install_ghostty_fedora || echo "⚠️  Ghostty setup failed. Continuing." >&2
      ;;
    apt)
      install_ghostty_debian "$distro" || echo "⚠️  Ghostty setup failed. Continuing." >&2
      ;;
  esac
fi

# ==============================================================================
# 2. Containers: Docker
# ==============================================================================
if (( SKIP_DOCKER )); then
  echo "Skipping Docker installation and configuration."
else
  if command -v docker &>/dev/null && docker compose version &>/dev/null; then
    echo "✅ Docker is already installed."
  elif [[ "$PKG_MANAGER" == dnf ]]; then
    install_docker_fedora
  else
    install_docker_debian "$distro" "$suite"
  fi
  configure_docker_linux
fi

# ==============================================================================
# 3. Productivity: JetBrains Toolbox
# ==============================================================================
if (( ! HEADLESS )); then
  if command -v jetbrains-toolbox &>/dev/null || [[ -d "$HOME/.local/share/JetBrains/Toolbox" ]]; then
    echo "✅ JetBrains Toolbox is already installed."
  else
    echo "ℹ️  JetBrains Toolbox is not distributed via system package managers (dnf/apt). See MANUAL_INSTALLS_LINUX.md for manual setup."
  fi
fi

echo ""
if (( HEADLESS )); then
  echo "✅ Linux headless package setup finished!"
else
  echo "✅ Linux apps & packages setup finished! For manual tools, see MANUAL_INSTALLS_LINUX.md"
fi
