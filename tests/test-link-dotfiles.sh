#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export HOME="$scratch/home"
mkdir "$HOME"
git config --file "$HOME/.gitconfig" user.name "Local User"
./install.sh --link-only --headless
[[ -L "$HOME/.gitconfig" && ! -L "$HOME/.config/nvim" && -L "$HOME/.config/nvim/init.lua" ]]
[[ ! -e "$HOME/.config/ghostty" ]]
./install.sh --link-only
[[ -L "$HOME/.config/ghostty/config" ]]
[[ $(git config --global --includes --get user.name) == "Local User" ]]

export HOME="$scratch/existing"
mkdir "$HOME"
echo '# original' > "$HOME/.gitconfig"
echo '# local' > "$HOME/.gitconfig.local"
touch "$HOME/.zshrc"
if ./install.sh --link-only; then
  echo "Expected .zshrc conflict" >&2
  exit 1
fi
grep -Fx '# original' "$HOME/.gitconfig"
mv "$HOME/.zshrc" "$HOME/.zshrc.saved"
./install.sh --link-only
[[ -L "$HOME/.gitconfig" ]]
grep -Fx '# original' "$HOME"/.gitconfig.backup.*
grep -Fx '# local' "$HOME/.gitconfig.local"
