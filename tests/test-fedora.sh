#!/usr/bin/env bash
set -euo pipefail
IMAGE="${FEDORA_IMAGE:-fedora:latest}"
DISTRO=fedora
source "$(dirname "${BASH_SOURCE[0]}")/test-linux.sh"
