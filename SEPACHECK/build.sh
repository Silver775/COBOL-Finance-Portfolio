#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v cobc >/dev/null 2>&1 || { echo "Error: instala GnuCOBOL (cobc) antes de compilar." >&2; exit 127; }
mkdir -p bin
cobc -x -free -Wall -Wextra -Wno-terminator -Wno-obsolete -o "bin/SEPACHECK" "src/SEPACHECK.cbl"
echo "Compilado: bin/SEPACHECK"
