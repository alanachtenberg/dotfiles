#!/usr/bin/env bash
set -euo pipefail
IMAGE="${DEBIAN_IMAGE:-debian:stable}"
DISTRO=debian
source "$(dirname "${BASH_SOURCE[0]}")/test-linux.sh"
