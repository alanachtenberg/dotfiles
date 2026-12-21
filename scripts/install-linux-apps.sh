#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Install Linux apps and system packages (Ghostty, Docker) via dnf or apt.

Options:
  --headless   Skip desktop/GUI apps (Ghostty, JetBrains Toolbox notice)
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
    sudo dnf install -y ghostty
    return 0
  fi

  if ! dnf copr --help &>/dev/null; then
    echo "📦 Installing dnf5 COPR plugin..."
    sudo dnf install -y 'dnf5-command(copr)'
  fi

  local enabled_repos
  enabled_repos="$(dnf repo list --enabled 2>/dev/null || true)"
  if ! grep -qE "scottames[:/-]ghostty" <<< "$enabled_repos"; then
    echo "📦 Enabling Ghostty COPR repository (scottames/ghostty)..."
    sudo dnf copr enable -y scottames/ghostty
  fi

  echo "📦 Installing Ghostty via dnf..."
  sudo dnf install -y ghostty || echo "ℹ️  Could not install Ghostty via COPR. See MANUAL_INSTALLS_LINUX.md for alternative install methods."
}

install_ghostty_debian() {
  echo "🔄 Updating apt package list..."
  sudo apt-get update

  if command -v ghostty &>/dev/null; then
    echo "✅ Ghostty is already installed."
  elif apt-cache show ghostty &>/dev/null; then
    echo "📦 Installing Ghostty via apt..."
    sudo apt-get install -y ghostty
  elif command -v add-apt-repository &>/dev/null; then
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
      docker-compose-plugin
  fi

  configure_docker_linux
}

install_docker_debian() {
  if command -v docker &>/dev/null && docker compose version &>/dev/null; then
    echo "✅ Docker is already installed."
  else
    local distro_id=""
    local codename=""
    if [[ -r /etc/os-release ]]; then
      # shellcheck disable=SC1091
      . /etc/os-release
      distro_id="${ID:-}"
      if [[ "$distro_id" == "ubuntu" ]]; then
        codename="${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}"
      elif [[ "$distro_id" == "debian" ]]; then
        codename="${VERSION_CODENAME:-}"
      elif [[ -n "${UBUNTU_CODENAME:-}" ]]; then
        distro_id="ubuntu"
        codename="$UBUNTU_CODENAME"
      elif [[ "${ID_LIKE:-}" == *ubuntu* ]]; then
        distro_id="ubuntu"
        codename="${VERSION_CODENAME:-}"
      elif [[ "${ID_LIKE:-}" == *debian* ]]; then
        distro_id="debian"
        codename="${VERSION_CODENAME:-}"
      fi
    fi

    if [[ "$distro_id" != "ubuntu" && "$distro_id" != "debian" ]] || [[ -z "$codename" ]]; then
      echo "⚠️  Could not determine Ubuntu/Debian codename for Docker repo. See https://docs.docker.com/engine/install/"
      return 1
    fi

    sudo apt-get update
    sudo apt-get install -y ca-certificates curl

    if [[ ! -f "/etc/apt/keyrings/docker.asc" ]]; then
      echo "📦 Adding Docker GPG key..."
      sudo install -m 0755 -d /etc/apt/keyrings
      sudo curl -fsSL "https://download.docker.com/linux/${distro_id}/gpg" -o /etc/apt/keyrings/docker.asc
      sudo chmod a+r /etc/apt/keyrings/docker.asc
    fi

    if [[ ! -f "/etc/apt/sources.list.d/docker.sources" ]]; then
      echo "📦 Adding Docker repo (${distro_id}/${codename})..."
      sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/${distro_id}
Suites: ${codename}
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
      sudo apt-get update
    fi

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

# ==============================================================================
# 1. Terminal: Ghostty
# ==============================================================================
if (( HEADLESS )); then
  echo "ℹ️  Headless mode: skipping Ghostty."
else
  case "$PKG_MANAGER" in
    dnf)
      install_ghostty_fedora
      ;;
    apt)
      install_ghostty_debian
      ;;
  esac
fi

# ==============================================================================
# 2. Containers: Docker
# ==============================================================================
case "$PKG_MANAGER" in
  dnf)
    install_docker_fedora
    ;;
  apt)
    install_docker_debian
    ;;
esac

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
