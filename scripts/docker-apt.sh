# Shared by both Linux entry points before their first apt-get update.
docker_apt_release() {
  local ID="" ID_LIKE="" UBUNTU_CODENAME="" VERSION_CODENAME=""
  . /etc/os-release
  if [[ "$ID" == ubuntu || -n "$UBUNTU_CODENAME" || " $ID_LIKE " == *" ubuntu "* ]]; then
    docker_distro=ubuntu
    docker_suite=${UBUNTU_CODENAME:-$VERSION_CODENAME}
  elif [[ "$ID" == debian || " $ID_LIKE " == *" debian "* ]]; then
    docker_distro=debian
    docker_suite=$VERSION_CODENAME
  else
    echo "Cannot identify a supported Docker repository for $ID." >&2
    return 1
  fi
  [[ "$docker_suite" =~ ^[a-z0-9-]+$ ]] || return 1
}

docker_source() {
  cat <<SOURCE
Types: deb
URIs: https://download.docker.com/linux/${docker_distro}
Suites: $1
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
SOURCE
}

sync_docker_source() {
  local file=/etc/apt/sources.list.d/docker.sources old
  if [[ -e "$file" || -L "$file" ]]; then
    # Only upgrade the exact single-suite template emitted by this installer.
    [[ -f "$file" && ! -L "$file" ]] || return 0
    old=$(sed -n 's/^Suites: \([a-z0-9-]*\)$/\1/p' "$file")
    [[ -n "$old" && "$old" != "$docker_suite" ]] || return 0
    cmp -s "$file" <(docker_source "$old") || return 0
    echo "Updating Docker APT suite from $old to $docker_suite."
  elif [[ "$1" != create ]]; then
    return 0
  fi
  docker_source "$docker_suite" | sudo install -m 0644 /dev/stdin "$file"
}
