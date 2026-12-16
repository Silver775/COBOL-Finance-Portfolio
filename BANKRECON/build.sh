#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v cobc >/dev/null 2>&1; then
  echo "ERROR: GnuCOBOL no esta instalado o cobc no esta en PATH." >&2
  echo "Instalacion Debian/Ubuntu: sudo apt-get install gnucobol" >&2
  exit 127
fi

mkdir -p bin output
cobc -x -free -Wall -Wextra -Wno-terminator -Wno-obsolete -I src -o bin/BANKRECON src/BANKRECON.cbl
printf 'Compilacion correcta: %s/bin/BANKRECON\n' "$PWD"
