# Run the shared, platform-specific and optional machine-local bundles in order.
install_brew_bundles() (
  set -e
  if (( SKIP_DOCKER )); then
    export HOMEBREW_BUNDLE_BREW_SKIP="${HOMEBREW_BUNDLE_BREW_SKIP:+$HOMEBREW_BUNDLE_BREW_SKIP }docker docker-compose docker-buildx lazydocker"
    export HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:+$HOMEBREW_BUNDLE_CASK_SKIP }docker docker-desktop"
  fi
  if [[ "$1" == linux ]] && (( HEADLESS )); then
    export HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:+$HOMEBREW_BUNDLE_CASK_SKIP }font-jetbrains-mono-nerd-font"
  fi

  brew bundle --file="./Brewfile"
  if [[ "$1" == macos && -f ./Brewfile.macos ]]; then
    pause_step "Step 3: macOS applications via Brewfile.macos"
    brew bundle --file="./Brewfile.macos"
  fi
  if [[ -f "$HOME/.Brewfile.local" ]]; then
    echo "Installing machine-specific packages from ~/.Brewfile.local"
    brew bundle --file="$HOME/.Brewfile.local"
  fi
)
