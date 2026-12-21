#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Symlink dotfiles into \$HOME using GNU Stow.

Options:
  --headless   Skip desktop-only configs (ghostty)
  -h, --help   Show this help message
EOF
}

HEADLESS="${HEADLESS:-0}"
case "$HEADLESS" in
  1|true|TRUE|yes|YES) HEADLESS=1 ;;
  *) HEADLESS=0 ;;
esac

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

echo "🔗 Symlinking dotfiles into $HOME..."
cd "$(dirname "$0")/.."

# Folders to stow into $HOME
folders=(git zsh starship lazygit nvim mise)
if (( ! HEADLESS )); then
  folders+=(ghostty)
fi

command -v stow >/dev/null || { echo "GNU Stow is required." >&2; exit 1; }
mkdir -p "$HOME/.config"

# Keep machine settings outside the checkout. Git includes this file last.
target="$HOME/.gitconfig"
saved=""
if [[ -f "$target" && ! -L "$target" ]]; then
  saved="$HOME/.gitconfig.local"
  if [[ -e "$saved" || -L "$saved" ]]; then
    saved=$(mktemp "$HOME/.gitconfig.backup.XXXXXXXX")
    echo "Existing .gitconfig.local preserved. Review $saved for settings to merge."
  fi
  mv "$target" "$saved"
  echo "Moved $target to $saved"
fi

# Plan all packages together so a conflict prevents partial linking.
if ! stow --no-folding -v -R -t "$HOME" "${folders[@]}"; then
  if [[ -n "$saved" && ! -e "$target" && ! -L "$target" ]]; then
    mv "$saved" "$target"
    echo "Restored $target" >&2
  fi
  exit 1
fi

echo "✅ Dotfiles linked successfully!"
