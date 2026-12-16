#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/LOANSCH"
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
  : > "$TMP_DIR/data/loan_requests.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: prestamos validos (interes, cero, un mes, redondeo minimo) y rechazos.
reset_workspace
cat > "$TMP_DIR/data/loan_requests.dat" <<'DATA'
LOAN-2026-001|000010000000|00650|012
LOAN-2026-002|000000120000|00000|003
LOAN-2026-003|000000100000|10000|001
LOAN-SMALL|000000000005|00000|004

LOAN-FIELDS|000010000000|00650
LOAN-EXTRA|000010000000|00650|012|EXTRA
|000010000000|00650|012
LOAN-ID-TOO-LONG-1234|000010000000|00650|012
LOAN 001|000010000000|00650|012
LOAN-SHORTP|00001000000|00650|012
LOAN-ALPHAP|00001000000X|00650|012
LOAN-ZEROP|000000000000|00650|012
LOAN-SHORTR|000010000000|650|012
LOAN-ALPHAR|000010000000|0065X|012
LOAN-HIGHR|000010000000|10001|012
LOAN-SHORTT|000010000000|00650|12
LOAN-ALPHAT|000010000000|00650|01X
LOAN-ZEROT|000010000000|00650|000
LOAN-BIGT|000010000000|00650|361
DATA
run_program 4
assert_contains "$TMP_DIR/output/loan_summary.dat" 'LOAN-2026-001|000010000000|00650|012|00000000862965|00000000862955|012|00000000355570|00000010355570'
assert_contains "$TMP_DIR/output/loan_schedules.dat" 'LOAN-2026-001|001|00000000862965|00000000054167|00000000808798|00000009191202'
assert_contains "$TMP_DIR/output/loan_schedules.dat" 'LOAN-2026-001|012|00000000862955|00000000004649|00000000858306|00000000000000'
assert_contains "$TMP_DIR/output/loan_summary.dat" 'LOAN-2026-002|000000120000|00000|003|00000000040000|00000000040000|003|00000000000000|00000000120000'
assert_contains "$TMP_DIR/output/loan_summary.dat" 'LOAN-2026-003|000000100000|10000|001|00000000108333|00000000108333|001|00000000008333|00000000108333'
assert_contains "$TMP_DIR/output/loan_summary.dat" 'LOAN-SMALL|000000000005|00000|004|00000000000002|00000000000001|003|00000000000000|00000000000005'
assert_contains "$TMP_DIR/output/loan_schedules.dat" 'LOAN-SMALL|003|00000000000001|00000000000000|00000000000001|00000000000000'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-FIELDS|EXPECTED_4_FIELDS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-EXTRA|EXPECTED_4_FIELDS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" '|LOAN_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-ID-TOO-LONG-123|LOAN_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN 001|LOAN_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-SHORTP|PRINCIPAL_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-ALPHAP|PRINCIPAL_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-ZEROP|PRINCIPAL_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-SHORTR|RATE_MUST_BE_5_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-ALPHAR|RATE_MUST_BE_5_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-HIGHR|RATE_OUT_OF_RANGE'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-SHORTT|TERM_MUST_BE_3_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-ALPHAT|TERM_MUST_BE_3_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-ZEROT|TERM_OUT_OF_RANGE'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-BIGT|TERM_OUT_OF_RANGE'
assert_contains "$TMP_DIR/output/rejected_loans.dat" '|EMPTY_RECORD'
[[ "$(wc -l < "$TMP_DIR/output/loan_schedules.dat" | tr -d ' ')" -eq 20 ]] || fail "Numero de filas de calendario incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/loan_summary.dat" | tr -d ' ')" -eq 5 ]] || fail "Numero de filas de resumen incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_loans.dat" | tr -d ' ')" -eq 17 ]] || fail "Numero de prestamos rechazados incorrecto"

# 2. Lote sin rechazos: RC 0.
reset_workspace
printf 'LOAN-UNICO|000000100000|10000|001\n' > "$TMP_DIR/data/loan_requests.dat"
run_program 0
assert_contains "$TMP_DIR/output/loan_summary.dat" 'LOAN-UNICO|000000100000|10000|001|00000000108333|00000000108333|001|00000000008333|00000000108333'
[[ "$(wc -l < "$TMP_DIR/output/rejected_loans.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 3. Fichero vacio: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/loan_schedules.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de calendarios"
[[ "$(wc -l < "$TMP_DIR/output/loan_summary.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de resumen"
[[ "$(wc -l < "$TMP_DIR/output/rejected_loans.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazados"

# 4. Falta el fichero de entrada: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/loan_requests.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/loan_requests.dat'

# 5. Falta el directorio de salida: RC 12.
reset_workspace
printf 'LOAN-UNICO|000000100000|10000|001\n' > "$TMP_DIR/data/loan_requests.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/loan_schedules.dat'

printf 'LOANSCH: todas las pruebas automatizadas han finalizado correctamente.\n'
