#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if [[ ! -x "bin/CLAIMTRACK" ]]; then
  bash ./build.sh
fi

mkdir -p output
exec "./bin/CLAIMTRACK"
