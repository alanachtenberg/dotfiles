install_herdr_core() {
  local PATH="$HOME/.local/bin:$PATH"
  if ! command -v herdr-core >/dev/null; then
    echo "📦 Installing Herdr Core..."
    curl -fsSL https://releases.herdr.dev/core/install.sh | sh
  fi
  hc --version
}

install_tailscale() {
  if ! command -v tailscale >/dev/null; then
    echo "📦 Installing Tailscale..."
    curl -fsSL https://tailscale.com/install.sh | sh
  fi
  echo "Run sudo tailscale up to sign in."
}
