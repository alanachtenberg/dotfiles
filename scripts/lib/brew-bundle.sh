# Run the shared, platform-specific and optional machine-local bundles in order.
install_brew_bundles() (
  local platform=$1 skip_docker=$2 headless=$3
  set -e
  if (( skip_docker )); then
    export HOMEBREW_BUNDLE_BREW_SKIP="${HOMEBREW_BUNDLE_BREW_SKIP:+$HOMEBREW_BUNDLE_BREW_SKIP }docker docker-compose docker-buildx lazydocker"
    export HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:+$HOMEBREW_BUNDLE_CASK_SKIP }docker docker-desktop"
  fi
  if [[ "$platform" == linux ]] && (( headless )); then
    export HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:+$HOMEBREW_BUNDLE_CASK_SKIP }font-jetbrains-mono-nerd-font"
  fi

  brew bundle --file="./Brewfile"
  if [[ "$platform" == macos && -f ./Brewfile.macos ]]; then
    local pause_callback=$4
    "$pause_callback" "Step 3: macOS applications via Brewfile.macos"
    brew bundle --file="./Brewfile.macos"
  fi
  if [[ -f "$HOME/.Brewfile.local" ]]; then
    echo "Installing machine-specific packages from ~/.Brewfile.local"
    brew bundle --file="$HOME/.Brewfile.local"
  fi
)
