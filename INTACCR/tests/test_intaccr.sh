#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/INTACCR"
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
  printf '20261231\n' > "$TMP_DIR/data/process_date.dat"
  : > "$TMP_DIR/data/accrual_accounts.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: dias reales, 30E/360, interes cero, mismo dia y todos los rechazos.
reset_workspace
cat > "$TMP_DIR/data/accrual_accounts.dat" <<'DATA'
DEP-001|DEPOSIT|000001000000|00350|ACT/365|20261230
LOAN-001|LOAN|000010000000|00600|ACT/360|20261230
DEP-002|DEPOSIT|000000500000|05000|30E/360|20261130
DEP-ZERO|DEPOSIT|000001000000|00000|ACT/365|20261230
DEP-SAME|DEPOSIT|000001000000|00350|ACT/365|20261231

DEP-FIELDS|DEPOSIT|000001000000|00350|ACT/365
|DEPOSIT|000001000000|00350|ACT/365|20261230
DEP12345678901234|DEPOSIT|000001000000|00350|ACT/365|20261230
DEP 001|DEPOSIT|000001000000|00350|ACT/365|20261230
DEP-BADPROD|BOND|000001000000|00350|ACT/365|20261230
DEP-SHORTP|DEPOSIT|00000100000|00350|ACT/365|20261230
DEP-ALPHAP|DEPOSIT|00000100000X|00350|ACT/365|20261230
DEP-ZEROP|DEPOSIT|000000000000|00350|ACT/365|20261230
DEP-SHORTR|DEPOSIT|000001000000|350|ACT/365|20261230
DEP-ALPHAR|DEPOSIT|000001000000|0035X|ACT/365|20261230
DEP-HIGHR|DEPOSIT|000001000000|10001|ACT/365|20261230
DEP-BADDC|DEPOSIT|000001000000|00350|ACT/364|20261230
DEP-BADDATE|DEPOSIT|000001000000|00350|ACT/365|20260230
DEP-FUTURE|DEPOSIT|000001000000|00350|ACT/365|20270101
DEP-TOOLONG|DEPOSIT|000001000000|00350|ACT/365|20241231
DEP-EXTRA|DEPOSIT|000001000000|00350|ACT/365|20261230|EXTRA
DATA
run_program 4
assert_contains "$TMP_DIR/output/accrual_postings.dat" 'DEP-001|DEPOSIT|000001000000|00350|ACT/365|1|00000000000096|PAYABLE'
assert_contains "$TMP_DIR/output/accrual_postings.dat" 'LOAN-001|LOAN|000010000000|00600|ACT/360|1|00000000001667|RECEIVABLE'
assert_contains "$TMP_DIR/output/accrual_postings.dat" 'DEP-002|DEPOSIT|000000500000|05000|30E/360|30|00000000020833|PAYABLE'
assert_contains "$TMP_DIR/output/accrual_postings.dat" 'DEP-ZERO|DEPOSIT|000001000000|00000|ACT/365|1|00000000000000|PAYABLE'
assert_contains "$TMP_DIR/output/accrual_postings.dat" 'DEP-SAME|DEPOSIT|000001000000|00350|ACT/365|0|00000000000000|PAYABLE'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-FIELDS|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" '|ACCOUNT_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP1234567890123|ACCOUNT_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP 001|ACCOUNT_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-BADPROD|INVALID_PRODUCT'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-SHORTP|PRINCIPAL_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-ALPHAP|PRINCIPAL_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-ZEROP|PRINCIPAL_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-SHORTR|RATE_MUST_BE_5_DIGITS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-ALPHAR|RATE_MUST_BE_5_DIGITS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-HIGHR|RATE_OUT_OF_RANGE'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-BADDC|INVALID_DAY_COUNT'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-BADDATE|INVALID_LAST_ACCRUAL_DATE'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-FUTURE|DATE_BEFORE_LAST_ACCRUAL'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-TOOLONG|ACCRUAL_PERIOD_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'DEP-EXTRA|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" '|EMPTY_RECORD'
assert_contains "$TMP_DIR/stdout.txt" 'Interes total acumulado (centimos): 00000000000000022596'
[[ "$(wc -l < "$TMP_DIR/output/accrual_postings.dat" | tr -d ' ')" -eq 6 ]] || fail "Numero de postings incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_accounts.dat" | tr -d ' ')" -eq 18 ]] || fail "Numero de rechazos incorrecto"

# 2. Anio bisiesto y lote sin rechazos: RC 0.
reset_workspace
printf '20240229\n' > "$TMP_DIR/data/process_date.dat"
cat > "$TMP_DIR/data/accrual_accounts.dat" <<'DATA'
DEP-LEAP|DEPOSIT|000001000000|00365|ACT/365|20240228
LOAN-LEAP|LOAN|000001000000|00360|ACT/360|20240228
DATA
run_program 0
assert_contains "$TMP_DIR/output/accrual_postings.dat" 'DEP-LEAP|DEPOSIT|000001000000|00365|ACT/365|1|00000000000100|PAYABLE'
assert_contains "$TMP_DIR/output/accrual_postings.dat" 'LOAN-LEAP|LOAN|000001000000|00360|ACT/360|1|00000000000100|RECEIVABLE'
[[ "$(wc -l < "$TMP_DIR/output/rejected_accounts.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 3. Fichero de cuentas vacio: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/accrual_postings.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de postings"
[[ "$(wc -l < "$TMP_DIR/output/rejected_accounts.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazados"

# 4. Falta el fichero de fecha de proceso: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/process_date.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/process_date.dat'

# 5. Fecha de proceso invalida: RC 12.
reset_workspace
printf '20260230\n' > "$TMP_DIR/data/process_date.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'fecha de proceso invalida'

# 6. Falta el fichero de cuentas: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/accrual_accounts.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/accrual_accounts.dat'

# 7. Falta el directorio de salida: RC 12.
reset_workspace
printf 'DEP-001|DEPOSIT|000001000000|00350|ACT/365|20261230\n' > "$TMP_DIR/data/accrual_accounts.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/accrual_postings.dat'

printf 'INTACCR: todas las pruebas automatizadas han finalizado correctamente.\n'
