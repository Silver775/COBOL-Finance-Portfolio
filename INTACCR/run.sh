#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -x "bin/INTACCR" ]]; then bash ./build.sh; fi
"./bin/INTACCR"
