#!/usr/bin/env bash
# NovaComet Rebirth - build native Linux executable
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
source tools/env.sh

echo "Building Linux target..."
lime build linux -clean "$@"
echo "Build output: export/release/linux/bin/"
