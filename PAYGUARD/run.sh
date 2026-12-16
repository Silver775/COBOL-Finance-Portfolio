#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -x "bin/PAYGUARD" ]]; then
  bash ./build.sh
fi
exec "./bin/PAYGUARD"
