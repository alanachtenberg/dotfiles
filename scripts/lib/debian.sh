# Read os-release in a subshell so its variables stay isolated.
apt_release() (
  local distro suite
  local ID="" ID_LIKE="" UBUNTU_CODENAME="" VERSION_CODENAME=""
  . /etc/os-release
  if [[ "$ID" == ubuntu || -n "$UBUNTU_CODENAME" || " $ID_LIKE " == *" ubuntu "* ]]; then
    distro=ubuntu
    suite=${UBUNTU_CODENAME:-$VERSION_CODENAME}
  elif [[ "$ID" == debian || " $ID_LIKE " == *" debian "* ]]; then
    distro=debian
    suite=$VERSION_CODENAME
  else
    echo "Cannot identify a supported APT release for $ID." >&2
    return 1
  fi
  [[ "$suite" =~ ^[a-z0-9-]+$ ]] || return 1
  printf '%s %s\n' "$distro" "$suite"
)

install_debian_deps() {
  local headless=$1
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
  if (( ! headless )); then
    pkgs+=(fontconfig)
  fi
  sudo apt-get install -y "${pkgs[@]}"
}

install_ghostty_debian() {
  local distro=$1
  echo "🔄 Updating apt package list..."
  sudo apt-get update || return 1

  if command -v ghostty &>/dev/null; then
    echo "✅ Ghostty is already installed."
  elif apt-cache show ghostty &>/dev/null; then
    echo "📦 Installing Ghostty via apt..."
    sudo apt-get install -y ghostty || return 1
  elif [[ "$distro" == ubuntu ]] && command -v add-apt-repository &>/dev/null; then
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
