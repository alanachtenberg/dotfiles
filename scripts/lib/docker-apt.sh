docker_source() {
  local distro=$1 suite=$2
  cat <<SOURCE
Types: deb
URIs: https://download.docker.com/linux/$distro
Suites: $suite
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
SOURCE
}

sync_docker_source() {
  local mode=$1 distro=$2 suite=$3
  local file=/etc/apt/sources.list.d/docker.sources old
  if [[ -e "$file" || -L "$file" ]]; then
    # Only upgrade the exact single-suite template emitted by this installer.
    [[ -f "$file" && ! -L "$file" ]] || return 0
    old=$(sed -n 's/^Suites: \([a-z0-9-]*\)$/\1/p' "$file")
    [[ -n "$old" && "$old" != "$suite" ]] || return 0
    cmp -s "$file" <(docker_source "$distro" "$old") || return 0
    echo "Updating Docker APT suite from $old to $suite."
  elif [[ "$mode" != create ]]; then
    return 0
  fi
  docker_source "$distro" "$suite" | sudo install -m 0644 /dev/stdin "$file"
}

install_docker_debian() {
  local distro=$1 suite=$2
  sudo apt-get update
  sudo apt-get install -y ca-certificates curl

  if [[ ! -f "/etc/apt/keyrings/docker.asc" ]]; then
    echo "📦 Adding Docker GPG key..."
    sudo install -m 0755 -d /etc/apt/keyrings
    sudo curl -fsSL "https://download.docker.com/linux/${distro}/gpg" -o /etc/apt/keyrings/docker.asc
    sudo chmod a+r /etc/apt/keyrings/docker.asc
  fi

  sync_docker_source create "$distro" "$suite"
  sudo apt-get update

  echo "📦 Installing Docker via apt..."
  sudo apt-get install -y \
    docker-ce \
    docker-ce-cli \
    containerd.io \
    docker-buildx-plugin \
    docker-compose-plugin
}
