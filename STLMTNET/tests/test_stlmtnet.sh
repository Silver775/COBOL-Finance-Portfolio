#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/STLMTNET"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_contains() {
  local file="$1" expected="$2"
  grep -Fq -- "$expected" "$file" || fail "No se encontro '$expected' en $file"
}

run_program() {
  local expected_rc="$1"
  local actual_rc
  set +e
  (cd "$TMP_DIR" && "$BINARY") >"$TMP_DIR/stdout.txt" 2>&1
  actual_rc=$?
  set -e
  [[ "$actual_rc" -eq "$expected_rc" ]] || {
    cat "$TMP_DIR/stdout.txt" >&2
    fail "RC esperado $expected_rc, obtenido $actual_rc"
  }
}

reset_workspace() {
  rm -rf "$TMP_DIR/data" "$TMP_DIR/output"
  mkdir -p "$TMP_DIR/data" "$TMP_DIR/output"
  : > "$TMP_DIR/data/obligations.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: neteo por contraparte/divisa, normalizacion y todos los motivos de rechazo.
reset_workspace
cat > "$TMP_DIR/data/obligations.dat" <<'DATA'
OBL-A|CP-ALPHA|EUR|RECEIVE|000015000000
OBL-B|CP-ALPHA|EUR|PAY|000005000000
OBL-C|CP-ALPHA|USD|PAY|000003000000
OBL-D|CP-BETA|eur|receive|000002000000
OBL-E|CP-BETA|EUR|PAY|000002000000
OBL-F|CP-GAMMA|GBP|RECEIVE|000001250000
OBL-G|CP-GAMMA|GBP|PAY|000001000000

OBL-NOFIELDS|CP-ALPHA|EUR|RECEIVE
OBL-EXTRA|CP-ALPHA|EUR|RECEIVE|000000000001|EXTRA
|CP-ALPHA|EUR|RECEIVE|000000000001
OBL12345678901234|CP-ALPHA|EUR|RECEIVE|000000000001
OBL SPACE|CP-ALPHA|EUR|RECEIVE|000000000001
OBL-NOCP||EUR|RECEIVE|000000000001
OBL-LONGCP|CP12345678901|EUR|RECEIVE|000000000001
OBL-SPACECP|CP ALPHA|EUR|RECEIVE|000000000001
OBL-BADCUR|CP-ALPHA|EU|RECEIVE|000000000001
OBL-BADCUR2|CP-ALPHA|E1R|RECEIVE|000000000001
OBL-BADDIR|CP-ALPHA|EUR|SEND|000000000001
OBL-SHORTAMT|CP-ALPHA|EUR|RECEIVE|00000000001
OBL-ALPHAAMT|CP-ALPHA|EUR|RECEIVE|00000000001X
OBL-ZERO|CP-ALPHA|EUR|RECEIVE|000000000000
OBL-A|CP-ALPHA|EUR|PAY|000000000001
DATA
run_program 4
assert_contains "$TMP_DIR/output/net_positions.dat" 'CP-ALPHA|EUR|000000015000000|000000005000000|RECEIVE|000000010000000|2'
assert_contains "$TMP_DIR/output/net_positions.dat" 'CP-ALPHA|USD|000000000000000|000000003000000|PAY|000000003000000|1'
assert_contains "$TMP_DIR/output/net_positions.dat" 'CP-BETA|EUR|000000002000000|000000002000000|FLAT|000000000000000|2'
assert_contains "$TMP_DIR/output/net_positions.dat" 'CP-GAMMA|GBP|000000001250000|000000001000000|RECEIVE|000000000250000|2'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" '|EMPTY_RECORD'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-NOFIELDS|EXPECTED_5_FIELDS'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-EXTRA|EXPECTED_5_FIELDS'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" '|OBLIGATION_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL1234567890123|OBLIGATION_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL SPACE|OBLIGATION_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-NOCP|COUNTERPARTY_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-LONGCP|COUNTERPARTY_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-SPACECP|COUNTERPARTY_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-BADCUR|INVALID_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-BADCUR2|INVALID_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-BADDIR|INVALID_DIRECTION'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-SHORTAMT|AMOUNT_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-ALPHAAMT|AMOUNT_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-ZERO|AMOUNT_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'OBL-A|DUPLICATE_OBLIGATION_ID'
assert_contains "$TMP_DIR/stdout.txt" 'Obligaciones validas: 0000000007'
assert_contains "$TMP_DIR/stdout.txt" 'Obligaciones rechazadas: 0000000016'
assert_contains "$TMP_DIR/stdout.txt" 'Posiciones de neteo: 0004'
[[ "$(wc -l < "$TMP_DIR/output/net_positions.dat" | tr -d ' ')" -eq 5 ]] || fail "Numero de posiciones incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_obligations.dat" | tr -d ' ')" -eq 17 ]] || fail "Numero de rechazos incorrecto"

# 2. Lote solo valido: RC 0 y sin rechazos.
reset_workspace
cat > "$TMP_DIR/data/obligations.dat" <<'DATA'
OBL-001|CP-001|EUR|RECEIVE|000001000000
OBL-002|CP-001|EUR|PAY|000000400000
DATA
run_program 0
assert_contains "$TMP_DIR/output/net_positions.dat" 'CP-001|EUR|000000001000000|000000000400000|RECEIVE|000000000600000|2'
[[ "$(wc -l < "$TMP_DIR/output/rejected_obligations.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 3. Fichero de obligaciones vacio: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/net_positions.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de posiciones"
[[ "$(wc -l < "$TMP_DIR/output/rejected_obligations.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazados"

# 4. Falta el fichero de obligaciones: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/obligations.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/obligations.dat'

# 5. Falta el directorio de salida: RC 12.
reset_workspace
printf 'OBL-001|CP-001|EUR|RECEIVE|000001000000\n' > "$TMP_DIR/data/obligations.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/net_positions.dat'

# 6. Capacidad de posiciones: 101 pares contraparte/divisa distintos -> RC 8.
reset_workspace
for ((n = 1; n <= 101; n++)); do
  printf 'CAP-%03d|CP-%03d|EUR|RECEIVE|000000000100\n' "$n" "$n"
done > "$TMP_DIR/data/obligations.dat"
run_program 8
assert_contains "$TMP_DIR/output/rejected_obligations.dat" 'CAP-101|CAPACITY_EXCEEDED'
assert_contains "$TMP_DIR/stdout.txt" 'Obligaciones validas: 0000000100'
assert_contains "$TMP_DIR/stdout.txt" 'Obligaciones rechazadas: 0000000001'
assert_contains "$TMP_DIR/stdout.txt" 'Posiciones de neteo: 0100'
[[ "$(wc -l < "$TMP_DIR/output/net_positions.dat" | tr -d ' ')" -eq 101 ]] || fail "Capacidad de posiciones incorrecta"
[[ "$(wc -l < "$TMP_DIR/output/rejected_obligations.dat" | tr -d ' ')" -eq 2 ]] || fail "Rechazo por capacidad incorrecto"

printf 'STLMTNET: todas las pruebas automatizadas han finalizado correctamente.\n'
