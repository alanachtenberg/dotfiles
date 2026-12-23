# SSH commands read .zshenv even when the shell is non-interactive.
typeset -U path PATH
if [[ -d /home/linuxbrew/.linuxbrew/bin ]]; then
  path=(/home/linuxbrew/.linuxbrew/bin $path)
fi
path=("$HOME/.local/bin" $path)

if [[ -f "$HOME/.zshenv.local" ]]; then
  source "$HOME/.zshenv.local"
fi
