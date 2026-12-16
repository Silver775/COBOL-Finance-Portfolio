#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v "${COBC:-cobc}" >/dev/null 2>&1; then
  echo "Error: GnuCOBOL no está instalado o cobc no está en PATH." >&2
  exit 127
fi

mkdir -p bin output
"${COBC:-cobc}" -x -free -Wall -Wextra -Wno-terminator -Wno-obsolete -o "bin/CLAIMTRACK" "src/CLAIMTRACK.cbl"
echo "Compilación correcta: bin/CLAIMTRACK"
