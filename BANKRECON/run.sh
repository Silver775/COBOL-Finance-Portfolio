#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ -x bin/BANKRECON ]] || bash ./build.sh
exec ./bin/BANKRECON
