#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -x "bin/LIMITMON" ]]; then bash ./build.sh; fi
"./bin/LIMITMON"
