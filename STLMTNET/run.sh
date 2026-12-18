#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -x "bin/STLMTNET" ]]; then bash ./build.sh; fi
"./bin/STLMTNET"
