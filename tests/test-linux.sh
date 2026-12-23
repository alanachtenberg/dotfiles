#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="${CONTAINER_ENGINE:-docker}"
MODE="${1:-both}"

usage() {
  cat <<EOF
Usage: $(basename "$0") [both|headless|full]

Verify the Linux install scripts inside a clean ${DISTRO} container.

Modes:
  both      (default) Run headless install, verify, then run full install in the
            same container to verify upgrade & idempotency in one pass.
  headless  Test ./install.sh --headless --no-pause only.
  full      Test ./install.sh --no-pause only.

Environment variables:
  FEDORA_IMAGE or DEBIAN_IMAGE overrides the image (current: $IMAGE)
  CONTAINER_ENGINE   Container runtime to use (default: docker)
EOF
}

case "$MODE" in
  both|headless|full) ;;
  -h|--help)
    usage
    exit 0
    ;;
  *)
    echo "⚠️  Unknown mode: $MODE" >&2
    usage >&2
    exit 1
    ;;
esac

echo "========================================================================"
echo "Testing ${IMAGE} (${MODE}) using ${ENGINE}"
echo "Repo: ${REPO_DIR}"
echo "========================================================================"

"$ENGINE" run --rm -i \
  -v "${REPO_DIR}:/src/dotfiles:ro" \
  "$IMAGE" \
  bash -c 'exec bash -c "$(cat)" test-linux "$@"' -- "$MODE" "$DISTRO" <<'OUTER_EOF'
set -euo pipefail
MODE="$1"

DISTRO=$2
if [[ "$DISTRO" == debian ]]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update
  apt-get install -y sudo passwd
else
  dnf install -y sudo shadow-utils
fi
useradd -m -s /bin/bash testuser
echo 'testuser ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/testuser
chmod 0440 /etc/sudoers.d/testuser

cp -a /src/dotfiles /home/testuser/dotfiles
chown -R testuser:testuser /home/testuser/dotfiles

verify_state() {
  local expected_mode="$1"
  echo "--- Verifying assertions (${expected_mode}) ---"
  sudo -H -u testuser env DISTRO="$DISTRO" MODE="${expected_mode}" bash -s <<'INNER_EOF'
set -euo pipefail
# Test startup before loading Brew in the verification process.
cd "$HOME"
env -i HOME="$HOME" PATH=/usr/bin:/bin zsh -c 'hc --version && herdr-core --version && command -v herdr'
for flags in -ic -lic; do
  env -i HOME="$HOME" USER="$(id -un)" PATH=/usr/bin:/bin TERM=xterm SHELL=/bin/bash zsh "$flags" '
    command -v brew && command -v starship &&
      [[ $STARSHIP_SHELL == zsh && $PROMPT == *starship* ]]
  ' || { echo "FAIL: Brew or Starship missing in zsh $flags" >&2; exit 1; }
done
eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"

for bin in zsh tldr starship atuin zoxide fzf mise lazygit nvim wt docker; do
  if ! command -v "$bin" >/dev/null; then
    echo "FAIL: missing command '$bin'" >&2
    exit 1
  fi
done

docker compose version

if [[ " $(id -nG) " != *" docker "* ]]; then
  echo "FAIL: testuser not in docker group" >&2
  exit 1
fi

LOGIN_SHELL="$(getent passwd testuser | cut -d: -f7)"
if [[ "$(basename "$LOGIN_SHELL")" != "zsh" ]]; then
  echo "FAIL: default shell is '$LOGIN_SHELL', expected zsh" >&2
  exit 1
fi

for path in ~/.zshrc ~/CHEATSHEET.md ~/.gitconfig ~/.config/starship.toml ~/.config/lazygit/config.yml ~/.config/nvim/init.lua ~/.config/mise/config.toml; do
  if [[ ! -e "$path" ]]; then
    echo "FAIL: missing stowed file '$path'" >&2
    exit 1
  fi
done

CASKS="$(brew list --cask)"
for cask in antigravity-cli claude-code@latest codex; do
  if ! grep -qx "$cask" <<< "$CASKS"; then
    echo "FAIL: missing cask '$cask'" >&2
    exit 1
  fi
done

if [[ "$DISTRO" == debian ]]; then
  . /etc/os-release
  grep -Fx "Suites: $VERSION_CODENAME" /etc/apt/sources.list.d/docker.sources
  if grep -rsq 'mkasberg/ghostty-ubuntu' /etc/apt/sources.list.d; then
    echo "FAIL: Ubuntu PPA configured on Debian" >&2
    exit 1
  fi
fi

if [[ "$MODE" == "headless" ]]; then
  if [[ "$DISTRO" == fedora ]]; then
    ! rpm -q wl-clipboard >/dev/null 2>&1 || { echo "FAIL: wl-clipboard should not be installed in headless mode" >&2; exit 1; }
    # Fedora development tools can pull in fontconfig even on headless installs.
  fi
  ! command -v ghostty >/dev/null 2>&1  || { echo "FAIL: ghostty should not be installed in headless mode" >&2; exit 1; }
  [[ ! -e ~/.config/ghostty ]]          || { echo "FAIL: ~/.config/ghostty should not be stowed in headless mode" >&2; exit 1; }
  ! grep -qx "font-jetbrains-mono-nerd-font" <<< "$CASKS" || { echo "FAIL: Nerd Font should be skipped in headless mode" >&2; exit 1; }
else
  if [[ "$DISTRO" == fedora ]]; then
    rpm -q wl-clipboard >/dev/null
    rpm -q fontconfig >/dev/null
    command -v ghostty >/dev/null
  else
    command -v fc-cache >/dev/null
  fi
  [[ -e ~/.config/ghostty/config ]]
  grep -qx "font-jetbrains-mono-nerd-font" <<< "$CASKS"
fi

echo "✅ ALL ASSERTIONS PASSED (${MODE})"
INNER_EOF
}

if [[ "$MODE" == "headless" || "$MODE" == "both" ]]; then
  echo "--- Pass: headless install ---"
  sudo -H -u testuser bash -lc "cd ~/dotfiles && NONINTERACTIVE=1 ./install.sh --headless --no-pause"
  verify_state headless
fi

if [[ "$MODE" == "full" || "$MODE" == "both" ]]; then
  echo "--- Pass: full install ---"
  sudo -H -u testuser bash -lc "cd ~/dotfiles && NONINTERACTIVE=1 ./install.sh --no-pause"
  verify_state full
  if [[ "$MODE" == both ]]; then
    if [[ "$DISTRO" == debian ]]; then
      sed -i 's/^Suites:.*/Suites: obsolete/' /etc/apt/sources.list.d/docker.sources
    fi
    echo "--- Repeat full install with existing links and login shell ---"
    sudo -H -u testuser bash -lc "cd ~/dotfiles && NONINTERACTIVE=1 ./install.sh --no-pause"
    verify_state full
  fi
fi
OUTER_EOF
