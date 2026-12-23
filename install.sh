#!/usr/bin/env bash
set -euo pipefail

fail() { echo "$*" >&2; exit 1; }

mode=auto
headless=false
pause=true
skip_docker=false
tailscale=false
for arg in "$@"; do
  case "$arg" in
    --link-only|--devcontainer)
      [[ "$mode" == auto ]] || fail "Choose one installation mode."
      mode=$arg ;;
    --headless) headless=true ;;
    --skip-docker) skip_docker=true ;;
    --tailscale) tailscale=true ;;
    --no-pause) pause=false ;;
    -h|--help)
      cat <<'HELP'
Usage: ./install.sh [options]

Install tools, link dotfiles and set up runtimes on Linux or macOS.
Codespaces defaults to --devcontainer.

Modes (choose one):
  --devcontainer  Link dotfiles and install runtimes if mise is available.
  --link-only     Only link dotfiles. Both lightweight modes require GNU Stow.

Options:
  --headless      Skip Linux desktop apps, fonts and Ghostty links.
                  With --link-only, skip the Ghostty links.
  --skip-docker   Skip Docker Engine or Desktop, Compose, Buildx and LazyDocker.
                  Leave existing Docker installs and group membership alone.
                  Only applies to Linux and macOS package installs.
  --tailscale     Install Tailscale on Linux. Sign in separately.
  --no-pause      Skip timed pauses. Other prompts may still appear.
  -h, --help      Show this help and exit.

Linux and macOS package installs also run ~/.Brewfile.local if it exists.

Examples:
  ./install.sh                              Install for this machine
  ./install.sh --skip-docker                Desktop without Docker
  ./install.sh --headless --skip-docker --no-pause
  ./install.sh --link-only --headless       Refresh links on a server
HELP
      exit 0 ;;
    *) fail "Unknown option: $arg. Run ./install.sh --help." ;;
  esac
done

os=$(uname -s)
if [[ "$mode" == auto && "${CODESPACES:-}" == true ]]; then
  mode=--devcontainer
fi
set --
case "$mode" in
  --link-only) script=link-dotfiles ;;
  --devcontainer) script=install-devcontainer ;;
  auto)
    case "$os" in
      Linux) script=install-linux ;;
      Darwin) script=install-macos ;;
      *) fail "Unsupported platform: $os" ;;
    esac ;;
esac
if $headless; then
  case "$script" in
    install-linux|link-dotfiles) set -- --headless ;;
    *) fail "--headless requires Linux installation or --link-only." ;;
  esac
fi
if $skip_docker; then
  case "$script" in
    install-linux|install-macos) set -- "$@" --skip-docker ;;
    *) fail "--skip-docker is unnecessary with --link-only or --devcontainer. Omit it." ;;
  esac
fi
if $tailscale; then
  [[ "$script" == install-linux ]] || fail "--tailscale requires a Linux package install."
  set -- "$@" --tailscale
fi
if ! $pause && [[ "$script" != link-dotfiles ]]; then
  set -- "$@" --no-pause
fi

# A downloaded command (bash -c) has no source file. Keep stdin for prompts.
if [[ -z "${BASH_SOURCE[0]:-}" ]]; then
  repo=https://github.com/alanachtenberg/dotfiles.git
  root="$HOME/dotfiles"
  if ! command -v git >/dev/null || ! git --version >/dev/null 2>&1; then
    if [[ "$os" == Darwin ]]; then
      xcode-select --install || true
      fail "Finish installing Apple's Command Line Tools, then rerun this command."
    elif command -v dnf >/dev/null; then
      sudo dnf install -y git
    elif command -v apt-get >/dev/null; then
      sudo apt-get update
      sudo apt-get install -y git ca-certificates
    else
      fail "Install Git and rerun this command."
    fi
  fi
  if [[ -e "$root" || -L "$root" ]]; then
    [[ -d "$root/.git" ]] || fail "Refusing to overwrite $root."
    case "$(git -C "$root" remote get-url origin)" in
      "$repo" | "${repo%.git}" | git@github.com:alanachtenberg/dotfiles.git) ;;
      *) fail "Unexpected Git origin in $root. Leaving it untouched." ;;
    esac
    echo "Using existing checkout at $root without updating it."
  else
    git clone --branch main "$repo" "$root"
  fi
else
  root=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
fi

installer="$root/scripts/$script.sh"
[[ -x "$installer" ]] || fail "Missing executable $installer. Check your dotfiles version."
exec "$installer" "$@"
