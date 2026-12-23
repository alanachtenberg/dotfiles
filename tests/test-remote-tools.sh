#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/lib/remote-tools.sh
scratch=$(mktemp -d)
trap '/bin/rm -rf "$scratch"' EXIT
export HOME="$scratch"
mkdir -p "$HOME/bin" "$HOME/.local/bin"
ln -s /bin/sh "$HOME/bin/sh"
export PATH="$scratch/bin"

# Simulate the two upstream installers without using the network or sudo.
curl() {
  case "$2" in
    https://releases.herdr.dev/core/install.sh)
      echo '/bin/ln -s /bin/true "$HOME/.local/bin/herdr-core"
            /bin/ln -s herdr-core "$HOME/.local/bin/hc"' ;;
    https://tailscale.com/install.sh)
      echo '/bin/ln -s /bin/true "$HOME/bin/tailscale"' ;;
    *) return 1 ;;
  esac
}

install_herdr_core
install_herdr_core
[[ ! -e "$HOME/bin/tailscale" ]]
install_tailscale
install_tailscale
[[ -x "$HOME/bin/tailscale" ]]
