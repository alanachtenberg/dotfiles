install_fedora_deps() {
  local headless=$1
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
  if (( ! headless )); then
    pkgs+=(wl-clipboard fontconfig)
  fi
  sudo dnf install -y "${pkgs[@]}"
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

install_docker_fedora() {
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
}
