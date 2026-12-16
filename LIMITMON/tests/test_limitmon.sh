#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/LIMITMON"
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
  : > "$TMP_DIR/data/fx_rates.dat"
  : > "$TMP_DIR/data/customer_limits.dat"
  : > "$TMP_DIR/data/exposures.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: conversiones, agregacion por cliente, limite superado y rechazos.
reset_workspace
cat > "$TMP_DIR/data/fx_rates.dat" <<'DATA'
EUR|1000000
USD|0920000
GBP|1170000
chf|1040000
JPY|0000000
EUR|1000000
EURO|1000000
E1R|1000000
SEK|92000
NOK|11700X0
DKK|1040000|EXTRA
CAD

DATA
cat > "$TMP_DIR/data/customer_limits.dat" <<'DATA'
CUST-001|LOW|000001000000
CUST-002|MEDIUM|000005000000
CUST-003|HIGH|000002000000
CUST-004|low|000000500000
BAD-CUST|LOW|000000000000
CUST-001|LOW|000001000000
|LOW|000001000000
CUST-ID-TOO-LONG-13|LOW|000001000000
CUST 005|LOW|000001000000
CUST-006|EXTREME|000001000000
CUST-007|LOW|00000100000
CUST-008|LOW|00000100000X
CUST-009|LOW|000001000000|EXTRA
CUST-010|LOW
CUST-011|MEDIUMX|000001000000

DATA
cat > "$TMP_DIR/data/exposures.dat" <<'DATA'
EXP-001|CUST-001|EUR|00000600000
EXP-002|CUST-001|USD|00000600000
EXP-003|CUST-002|EUR|00002000000
EXP-004|CUST-002|GBP|00001000000
EXP-005|CUST-003|CHF|00001000000
EXP-006|CUST-002|eur|00001000000
EXP-007|CUST-001|JPY|00001000000
EXP-008|CUST-999|EUR|00001000000
EXP-009|CUST-002|EUR|0000100000
EXP-010|CUST-002|EUR|00000000000
|CUST-002|EUR|00001000000
EXP12345678901234|CUST-002|EUR|00001000000
EXP 013|CUST-002|EUR|00001000000
EXP-014||EUR|00001000000
EXP-015|CUST-1234567890123|EUR|00001000000
EXP-016|CUST 002|EUR|00001000000
EXP-017|CUST-002|EURO|00001000000
EXP-018|CUST-002|E1R|00001000000
EXP-019|CUST-002|EUR|00001000000|EXTRA
EXP-021|CUST-002|EUR

DATA
run_program 4
assert_contains "$TMP_DIR/output/limit_utilization.dat" 'CUST-001|LOW|000001000000|000000001152000|11520|OVER_LIMIT'
assert_contains "$TMP_DIR/output/limit_utilization.dat" 'CUST-002|MEDIUM|000005000000|000000004170000|8340|WITHIN_LIMIT'
assert_contains "$TMP_DIR/output/limit_utilization.dat" 'CUST-003|HIGH|000002000000|000000001040000|5200|WITHIN_LIMIT'
assert_contains "$TMP_DIR/output/limit_utilization.dat" 'CUST-004|LOW|000000500000|000000000000000|0|WITHIN_LIMIT'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|JPY|RATE_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|EUR|DUPLICATE_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|EURO|INVALID_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|E1R|INVALID_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|SEK|RATE_MUST_BE_7_DIGITS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|NOK|RATE_MUST_BE_7_DIGITS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|DKK|EXPECTED_2_FIELDS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|CAD|EXPECTED_2_FIELDS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE||EMPTY_RECORD'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|BAD-CUST|LIMIT_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST-001|DUPLICATE_CUSTOMER_ID'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT||CUSTOMER_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST-ID-TOO-LONG|CUSTOMER_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST 005|CUSTOMER_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST-006|INVALID_RISK_GRADE'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST-007|LIMIT_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST-008|LIMIT_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST-009|EXPECTED_3_FIELDS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST-010|EXPECTED_3_FIELDS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|CUST-011|INVALID_RISK_GRADE'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-007|UNKNOWN_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-008|UNKNOWN_CUSTOMER'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-009|AMOUNT_MUST_BE_11_DIGITS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-010|AMOUNT_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE||EXPOSURE_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP1234567890123|EXPOSURE_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP 013|EXPOSURE_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-014|CUSTOMER_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-015|CUSTOMER_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-016|CUSTOMER_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-017|INVALID_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-018|INVALID_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-019|EXPECTED_4_FIELDS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE|EXP-021|EXPECTED_4_FIELDS'
assert_contains "$TMP_DIR/output/rejected_records.dat" 'EXPOSURE||EMPTY_RECORD'
[[ "$(wc -l < "$TMP_DIR/output/limit_utilization.dat" | tr -d ' ')" -eq 5 ]] || fail "Numero de filas de utilizacion incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_records.dat" | tr -d ' ')" -eq 37 ]] || fail "Numero de rechazos incorrecto"

# 2. Lote sin rechazos ni excesos: RC 0.
reset_workspace
printf 'EUR|1000000\nUSD|0920000\n' > "$TMP_DIR/data/fx_rates.dat"
printf 'CUST-001|LOW|000001000000\nCUST-002|HIGH|000001000000\n' > "$TMP_DIR/data/customer_limits.dat"
printf 'EXP-001|CUST-001|EUR|00000100000\nEXP-002|CUST-002|USD|00000500000\n' > "$TMP_DIR/data/exposures.dat"
run_program 0
assert_contains "$TMP_DIR/output/limit_utilization.dat" 'CUST-001|LOW|000001000000|000000000100000|1000|WITHIN_LIMIT'
assert_contains "$TMP_DIR/output/limit_utilization.dat" 'CUST-002|HIGH|000001000000|000000000460000|4600|WITHIN_LIMIT'
[[ "$(wc -l < "$TMP_DIR/output/rejected_records.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 3. Ficheros vacios: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/limit_utilization.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de utilizacion"
[[ "$(wc -l < "$TMP_DIR/output/rejected_records.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazados"

# 4. Falta un fichero de entrada: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/fx_rates.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/fx_rates.dat'

# 5. Falta el directorio de salida: RC 12.
reset_workspace
printf 'EUR|1000000\n' > "$TMP_DIR/data/fx_rates.dat"
printf 'CUST-001|LOW|000001000000\n' > "$TMP_DIR/data/customer_limits.dat"
printf 'EXP-001|CUST-001|EUR|00000100000\n' > "$TMP_DIR/data/exposures.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/limit_utilization.dat'

# 6. Desbordamiento de la tabla de divisas (maximo 50): RC 8.
reset_workspace
for ((i = 0; i < 51; i++)); do
  first=$(printf "\\$(printf '%03o' $((65 + i / 26)))")
  second=$(printf "\\$(printf '%03o' $((65 + i % 26)))")
  printf 'X%s%s|1000000\n' "$first" "$second" >> "$TMP_DIR/data/fx_rates.dat"
done
run_program 8
assert_contains "$TMP_DIR/output/rejected_records.dat" 'RATE|XBY|CAPACITY_EXCEEDED'
[[ "$(wc -l < "$TMP_DIR/output/rejected_records.dat" | tr -d ' ')" -eq 2 ]] || fail "La tabla de divisas llena no genero un unico rechazo"
[[ "$(wc -l < "$TMP_DIR/output/limit_utilization.dat" | tr -d ' ')" -eq 1 ]] || fail "La tabla de divisas llena no genero solo la cabecera"

# 7. Desbordamiento de la tabla de clientes (maximo 200): RC 8.
reset_workspace
for ((i = 1; i <= 201; i++)); do
  printf 'C%011d|LOW|000001000000\n' "$i" >> "$TMP_DIR/data/customer_limits.dat"
done
run_program 8
assert_contains "$TMP_DIR/output/rejected_records.dat" 'LIMIT|C00000000201|CAPACITY_EXCEEDED'
[[ "$(wc -l < "$TMP_DIR/output/rejected_records.dat" | tr -d ' ')" -eq 2 ]] || fail "La tabla de clientes llena no genero un unico rechazo"
[[ "$(wc -l < "$TMP_DIR/output/limit_utilization.dat" | tr -d ' ')" -eq 201 ]] || fail "La tabla de clientes llena no genero 200 clientes"

printf 'LIMITMON: todas las pruebas automatizadas han finalizado correctamente.\n'
