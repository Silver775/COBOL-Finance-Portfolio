#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -x "bin/LOANSCH" ]]; then bash ./build.sh; fi
"./bin/LOANSCH"
