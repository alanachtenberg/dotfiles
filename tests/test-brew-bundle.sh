#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source ./scripts/lib/brew-bundle.sh
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export HOME="$scratch/local home"
mkdir "$HOME"
pause_step() { :; }
brew() {
  echo "$2" >> "$scratch/files"
  if (( SKIP_DOCKER )); then
    [[ "$HOMEBREW_BUNDLE_BREW_SKIP" == 'existing docker docker-compose docker-buildx lazydocker' ]]
    [[ "$HOMEBREW_BUNDLE_CASK_SKIP" == *docker-desktop* ]]
  fi
  if (( HEADLESS )); then
    [[ "$HOMEBREW_BUNDLE_CASK_SKIP" == *font-jetbrains-mono-nerd-font* ]]
  fi
}
SKIP_DOCKER=0 HEADLESS=0
install_brew_bundles linux "$SKIP_DOCKER" "$HEADLESS"
[[ $(cat "$scratch/files") == '--file=./Brewfile' ]]
touch "$HOME/.Brewfile.local"
SKIP_DOCKER=1 HEADLESS=1
export HOMEBREW_BUNDLE_BREW_SKIP=existing
: > "$scratch/files"
install_brew_bundles linux "$SKIP_DOCKER" "$HEADLESS"
[[ $(cat "$scratch/files") == "$(printf '%s\n' --file=./Brewfile "--file=$HOME/.Brewfile.local")" ]]
HEADLESS=0
: > "$scratch/files"
install_brew_bundles macos "$SKIP_DOCKER" 0 pause_step
[[ $(cat "$scratch/files") == "$(printf '%s\n' --file=./Brewfile --file=./Brewfile.macos "--file=$HOME/.Brewfile.local")" ]]
[[ "$HOMEBREW_BUNDLE_BREW_SKIP" == existing ]]
