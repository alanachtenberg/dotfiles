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

install_ghostty_fedora() {
  if command -v ghostty &>/dev/null; then
    echo "✅ Ghostty is already installed."
    return 0
  fi

  if dnf list --available ghostty &>/dev/null; then
    echo "📦 Installing Ghostty via dnf..."
    sudo dnf install -y ghostty || return 1
    return 0
  fi

  if ! dnf copr --help &>/dev/null; then
    echo "📦 Installing dnf5 COPR plugin..."
    sudo dnf install -y 'dnf5-command(copr)' || return 1
  fi

  local enabled_repos
  enabled_repos="$(dnf repo list --enabled 2>/dev/null || true)"
  if ! grep -qE "scottames[:/-]ghostty" <<< "$enabled_repos"; then
    echo "📦 Enabling Ghostty COPR repository (scottames/ghostty)..."
    sudo dnf copr enable -y scottames/ghostty || return 1
  fi

  echo "📦 Installing Ghostty via dnf..."
  sudo dnf install -y ghostty || echo "ℹ️  Could not install Ghostty via COPR. See MANUAL_INSTALLS_LINUX.md for alternative install methods."
}

install_ghostty_debian() {
  echo "🔄 Updating apt package list..."
  sudo apt-get update || return 1

  if command -v ghostty &>/dev/null; then
    echo "✅ Ghostty is already installed."
  elif apt-cache show ghostty &>/dev/null; then
    echo "📦 Installing Ghostty via apt..."
    sudo apt-get install -y ghostty || return 1
  elif [[ "$docker_distro" == ubuntu ]] && command -v add-apt-repository &>/dev/null; then
    if ! grep -q -s -r "mkasberg/ghostty-ubuntu" /etc/apt/sources.list* 2>/dev/null; then
      echo "📦 Adding Ghostty community PPA..."
      sudo add-apt-repository -y ppa:mkasberg/ghostty-ubuntu || true
      sudo apt-get update || true
    fi
    echo "📦 Installing Ghostty via apt..."
    sudo apt-get install -y ghostty || echo "ℹ️  Could not install Ghostty via PPA. See MANUAL_INSTALLS_LINUX.md for alternative install methods."
  else
    echo "ℹ️  Ghostty is not available in standard apt repos. See MANUAL_INSTALLS_LINUX.md to install via snap or binary."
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

install_docker_fedora() {
  if command -v docker &>/dev/null && docker compose version &>/dev/null; then
    echo "✅ Docker is already installed."
  else
    if ! dnf config-manager --help &>/dev/null; then
      echo "📦 Installing dnf5 config-manager plugin..."
      sudo dnf install -y 'dnf5-command(config-manager)'
    fi

    local enabled_repos
    enabled_repos="$(dnf repo list --enabled 2>/dev/null || true)"
    if ! grep -q "docker-ce-stable" <<< "$enabled_repos"; then
      echo "📦 Adding Docker repo..."
      sudo dnf config-manager addrepo --overwrite --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo
    fi

    echo "📦 Installing Docker via dnf..."
    sudo dnf install -y \
      docker-ce \
      docker-ce-cli \
      containerd.io \
      docker-buildx-plugin \
      docker-compose-plugin || {
        local status=$?
        echo "Docker installation failed. Check the DNF error above and Fedora release support at https://docs.docker.com/engine/install/fedora/" >&2
        return "$status"
      }
  fi

  configure_docker_linux
}

install_docker_debian() {
  if command -v docker &>/dev/null && docker compose version &>/dev/null; then
    echo "✅ Docker is already installed."
  else
    sudo apt-get update
    sudo apt-get install -y ca-certificates curl

    if [[ ! -f "/etc/apt/keyrings/docker.asc" ]]; then
      echo "📦 Adding Docker GPG key..."
      sudo install -m 0755 -d /etc/apt/keyrings
      sudo curl -fsSL "https://download.docker.com/linux/${docker_distro}/gpg" -o /etc/apt/keyrings/docker.asc
      sudo chmod a+r /etc/apt/keyrings/docker.asc
    fi

    sync_docker_source create
    sudo apt-get update

    echo "📦 Installing Docker via apt..."
    sudo apt-get install -y \
      docker-ce \
      docker-ce-cli \
      containerd.io \
      docker-buildx-plugin \
      docker-compose-plugin
  fi

  configure_docker_linux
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

if [[ "$PKG_MANAGER" == apt ]]; then
  source ./scripts/docker-apt.sh
  docker_apt_release
  if (( ! SKIP_DOCKER )); then sync_docker_source refresh; fi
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
      install_ghostty_debian || echo "⚠️  Ghostty setup failed. Continuing." >&2
      ;;
  esac
fi

# ==============================================================================
# 2. Containers: Docker
# ==============================================================================
if (( SKIP_DOCKER )); then
  echo "Skipping Docker installation and configuration."
elif [[ "$PKG_MANAGER" == dnf ]]; then
  install_docker_fedora
else
  install_docker_debian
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
