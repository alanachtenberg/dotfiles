#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export HOME="$scratch" PATH="$scratch/bin:$PATH" CODESPACES=false
mkdir -p "$scratch/bin" "$scratch/source/scripts"
cp install.sh "$scratch/source"
cd "$scratch/source"
for script in install-linux install-macos install-devcontainer link-dotfiles; do
  printf '%s\n' '#!/bin/bash' 'echo "${0##*/} $*"' > "scripts/$script.sh"
done
chmod +x scripts/*.sh
printf '%s\n' '#!/bin/bash' 'echo "${OS_TEST:-Linux}"' > "$scratch/bin/uname"
chmod +x "$scratch/bin/uname"
[[ $(./install.sh --headless --no-pause) == 'install-linux.sh --headless --no-pause' ]]
[[ $(OS_TEST=Darwin ./install.sh --no-pause) == 'install-macos.sh --no-pause' ]]
[[ $(CODESPACES=true ./install.sh --no-pause) == 'install-devcontainer.sh --no-pause' ]]
[[ $(./install.sh --devcontainer --no-pause) == 'install-devcontainer.sh --no-pause' ]]
if ./install.sh --devcontainer --link-only; then exit 1; fi

# Redirect the public clone to a local fixture and prohibit network access.
git init -q -b main
git add .
git -c user.name=Test -c user.email=test@example.org commit -qm fixture
export GIT_ALLOW_PROTOCOL=file
git config --global "url.file://$PWD.insteadOf" https://github.com/alanachtenberg/dotfiles.git
launcher=$(cat install.sh)
cd "$HOME"
[[ $(bash -c "$launcher" -- --headless) == 'install-linux.sh --headless' ]]
git config --global --unset "url.file://$scratch/source.insteadOf"
echo keep > dotfiles/local
[[ $(bash -c "$launcher" -- --link-only --headless) == *'link-dotfiles.sh --headless' ]]
[[ -f dotfiles/local ]]
git -C dotfiles remote set-url origin https://example.org/unrelated
if bash -c "$launcher"; then exit 1; fi

# Help and platform routing must work before any packages are installed.
cd "$scratch/source"
[[ $(./install.sh -h) == "$(./install.sh --help)" ]]
[[ $(./install.sh -h) == *--skip-docker* ]]
[[ $(./install.sh --headless --skip-docker --no-pause) == 'install-linux.sh --headless --skip-docker --no-pause' ]]
[[ $(OS_TEST=Darwin ./install.sh --skip-docker) == 'install-macos.sh --skip-docker' ]]
if ./install.sh --link-only --skip-docker; then exit 1; fi
[[ $(./install.sh --headless --tailscale --skip-docker --no-pause) == 'install-linux.sh --headless --skip-docker --tailscale --no-pause' ]]
if OS_TEST=Darwin ./install.sh --tailscale; then exit 1; fi
if ./install.sh --link-only --tailscale; then exit 1; fi
if CODESPACES=true ./install.sh --tailscale; then exit 1; fi
