#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export HOME="$scratch/home"
mkdir "$HOME"
git config --file "$HOME/.gitconfig" user.name "Local User"
./install.sh --link-only --headless
[[ -L "$HOME/CHEATSHEET.md" && "$HOME/CHEATSHEET.md" -ef cheatsheet/CHEATSHEET.md ]]
[[ -L "$HOME/.gitconfig" && ! -L "$HOME/.config/nvim" && -L "$HOME/.config/nvim/init.lua" ]]
[[ ! -e "$HOME/.config/ghostty" ]]
./install.sh --link-only
[[ -L "$HOME/.config/ghostty/config" ]]
[[ $(git config --global --includes --get user.name) == "Local User" ]]

export HOME="$scratch/existing"
mkdir "$HOME"
echo '# original' > "$HOME/.gitconfig"
echo '# local' > "$HOME/.gitconfig.local"
echo '# custom' > "$HOME/.zshrc"
echo "# environment" > "$HOME/.zshenv"
echo '# local shell' > "$HOME/.zshrc.local"
mkdir "$HOME/.config"
touch "$HOME/.config/starship.toml"
if ./install.sh --link-only; then
  echo "Expected starship.toml conflict" >&2
  exit 1
fi
grep -Fx '# original' "$HOME/.gitconfig"
grep -Fx '# custom' "$HOME/.zshrc"
grep -Fx "# environment" "$HOME/.zshenv"
mv "$HOME/.config/starship.toml" "$HOME/starship.saved"
./install.sh --link-only
[[ -L "$HOME/.gitconfig" ]]
grep -Fx '# original' "$HOME"/.gitconfig.backup.*
grep -Fx '# local' "$HOME/.gitconfig.local"

[[ -L "$HOME/.zshrc" ]]
grep -Fx '# custom' "$HOME"/.zshrc.backup.*
grep -Fx "# environment" "$HOME"/.zshenv.backup.*
grep -Fx '# local shell' "$HOME/.zshrc.local"
unlink "$HOME/.zshrc"
unlink "$HOME/.zshenv"
echo '# custom' > "$HOME/.zshrc"
echo "# environment" > "$HOME/.zshenv"
./install.sh --link-only
./install.sh --link-only
env_backups=("$HOME"/.zshenv.backup.*)
[[ ${#env_backups[@]} == 1 && "$HOME/.zshenv" -ef zsh/.zshenv ]]
backups=("$HOME"/.zshrc.backup.*)
[[ ${#backups[@]} == 1 && -L "$HOME/.zshrc" ]]

export HOME="$scratch/identical"
mkdir "$HOME"
cp zsh/.zshrc "$HOME/.zshrc"
./install.sh --link-only
[[ -L "$HOME/.zshrc" ]]
! compgen -G "$HOME/.zshrc.backup.*" >/dev/null || exit 1
