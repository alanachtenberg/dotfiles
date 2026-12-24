# ==============================================================================
# Homebrew Shell Environment
# Automatically detects Apple Silicon, Linuxbrew, or Intel macOS paths
# ==============================================================================
if [[ -f "/opt/homebrew/bin/brew" ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -f "/home/linuxbrew/.linuxbrew/bin/brew" ]]; then
  eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
elif [[ -f "/usr/local/bin/brew" ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

# Keep local tools ahead of Homebrew after brew shellenv.
path=("$HOME/.local/bin" $path)

# ==============================================================================
# Brew-Installed Zsh Plugins (Fish-like experience)
# ==============================================================================
if command -v brew &>/dev/null; then
  BREW_PREFIX="${HOMEBREW_PREFIX:-$(brew --prefix)}"
  typeset -U fpath
  fpath=("$BREW_PREFIX/share/zsh/site-functions" $fpath)

  # Autosuggestions (ghost text as you type; hit Right-Arrow to complete)
  if [[ -f "$BREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
    source "$BREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  fi

fi

# ==============================================================================
# Interactive Tool Initializations
# ==============================================================================
# Register completions before fzf wraps the Tab widget.
if (( ! $+functions[compdef] )); then
  autoload -Uz compinit
  compinit
fi

command -v starship &>/dev/null && eval "$(starship init zsh)"
command -v zoxide   &>/dev/null && eval "$(zoxide init zsh)"
# Fzf provides Ctrl+T (files), Alt+C (cd), and tab completion; Atuin loads after so Atuin owns Ctrl+R
command -v fzf      &>/dev/null && source <(fzf --zsh)
command -v atuin    &>/dev/null && eval "$(atuin init zsh)"
command -v mise     &>/dev/null && eval "$(mise activate zsh)"

# ==============================================================================
# Aliases & Quality of Life
# ==============================================================================
alias l="eza --icons"
alias ll="eza -la --icons --git"
alias cheat='bat --style=plain --paging=always "$HOME/CHEATSHEET.md"'

# Intentionally left unaliased to maintain broad script, pipeline, and AI agent compatibility:
# alias cat="bat"
# alias ls="eza"

# Paste from Wayland clipboard on Ctrl+V
if command -v wl-paste &>/dev/null; then
  paste-clipboard() { LBUFFER+=$(wl-paste --no-newline 2>/dev/null); }
  zle -N paste-clipboard
  bindkey '^V' paste-clipboard
fi

# ==============================================================================
# Machine-Local Overrides (Work tokens, private secrets, custom paths)
# This file is gitignored so your public dotfiles repo stays clean and safe.
# ==============================================================================
if [[ -f "$HOME/.zshrc.local" ]]; then
  source "$HOME/.zshrc.local"
fi

if command -v wt >/dev/null 2>&1; then eval "$(command wt config shell init zsh)"; fi

# Load after all other widgets and key bindings.
if [[ -n "${BREW_PREFIX:-}" && -f "$BREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]]; then
  source "$BREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi
