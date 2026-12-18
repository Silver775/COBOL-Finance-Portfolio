#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/FEEBILL"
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
  cat > "$TMP_DIR/data/fee_plans.dat" <<'DATA'
BASIC|000000001000|000000100000|0005|00000050|000000005000
PREMIUM|000000002500|000000500000|0020|00000025|000000010000
SIMPLE|000000000500|000000070000|0003|00000100|000000002000
DATA
  : > "$TMP_DIR/data/accounts.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: exenciones, tope, normalizacion, recorte y todos los rechazos.
reset_workspace
cat > "$TMP_DIR/data/accounts.dat" <<'DATA'
ACC-A1|CUST-A|BASIC|000000250000|0008|ACTIVE
ACC-A2|CUST-A|PREMIUM|000000100000|0025|ACTIVE
ACC-B1|CUST-B|SIMPLE|000000060000|0010|ACTIVE
ACC-B2|CUST-B|BASIC|000000000000|0100|ACTIVE
ACC-C1|CUST-C|PREMIUM|000000600000|0021|ACTIVE
ACC-C2|CUST-C|SIMPLE|000000010000|0003|ACTIVE
  ACC-C3  | CUST-C | SIMPLE | 000000060000 | 0005 | active
ACC-D1|CUST-D|BASIC|000000300000|0001|INACTIVE
ACC-D2|CUST-D|UNKNOWN|000000300000|0001|ACTIVE
ACC-D3|CUST-D|BASIC|000000300000|0001|PAUSED
ACC-D4|CUST-D|BASIC|000000300000|001|ACTIVE
ACC-D5|CUST-D|BASIC|00000030000|0001|ACTIVE
ACC-D6|CUST-D|BASIC|000000300000|0001|ACTIVE|EXTRA
|CUST-D|BASIC|000000300000|0001|ACTIVE
ACC12345678901234|CUST-D|BASIC|000000300000|0001|ACTIVE
ACC SPACE|CUST-D|BASIC|000000300000|0001|ACTIVE
ACC-D7||BASIC|000000300000|0001|ACTIVE
ACC-D8|CUST123456789|BASIC|000000300000|0001|ACTIVE
ACC-D9|CUST D|BASIC|000000300000|0001|ACTIVE
ACC-D10|CUST-D||000000300000|0001|ACTIVE
ACC-D11|CUST-D|PLAN1234567|000000300000|0001|ACTIVE
ACC-D12|CUST-D|PLAN X|000000300000|0001|ACTIVE

ACC-A1|CUST-A|BASIC|000000250000|0008|ACTIVE
DATA
run_program 4
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-A1|CUST-A|BASIC|000000250000|0008|000000001000|000000000150|000000000000|MIN_BALANCE'
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-A2|CUST-A|PREMIUM|000000100000|0025|000000002500|000000000125|000000002625|NONE'
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-B1|CUST-B|SIMPLE|000000060000|0010|000000000500|000000000700|000000001200|NONE'
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-B2|CUST-B|BASIC|000000000000|0100|000000001000|000000004750|000000005000|NONE'
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-C1|CUST-C|PREMIUM|000000600000|0021|000000002500|000000000025|000000000000|MIN_BALANCE'
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-C2|CUST-C|SIMPLE|000000010000|0003|000000000500|000000000000|000000000500|NONE'
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-C3|CUST-C|SIMPLE|000000060000|0005|000000000500|000000000200|000000000700|NONE'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" '|EMPTY_RECORD'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D1|ACCOUNT_INACTIVE'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D2|PLAN_NOT_FOUND'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D3|INVALID_STATUS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D4|TXN_COUNT_MUST_BE_4_DIGITS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D5|AVG_BALANCE_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D6|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" '|ACCOUNT_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC1234567890123|ACCOUNT_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC SPACE|ACCOUNT_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D7|CUSTOMER_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D8|CUSTOMER_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D9|CUSTOMER_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D10|PLAN_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D11|PLAN_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-D12|PLAN_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'ACC-A1|DUPLICATE_ACCOUNT_ID'
assert_contains "$TMP_DIR/stdout.txt" 'Planes cargados: 0003'
assert_contains "$TMP_DIR/stdout.txt" 'Cuentas validas: 0000000007'
assert_contains "$TMP_DIR/stdout.txt" 'Cuentas rechazadas: 0000000017'
assert_contains "$TMP_DIR/stdout.txt" 'Cuentas exentas: 0002'
assert_contains "$TMP_DIR/stdout.txt" 'Base total (centimos): 000000000000008500'
assert_contains "$TMP_DIR/stdout.txt" 'Uso total (centimos): 000000000000005950'
assert_contains "$TMP_DIR/stdout.txt" 'Facturado total (centimos): 000000000000010025'
[[ "$(wc -l < "$TMP_DIR/output/fee_postings.dat" | tr -d ' ')" -eq 8 ]] || fail "Numero de postings incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_accounts.dat" | tr -d ' ')" -eq 18 ]] || fail "Numero de rechazos incorrecto"

# 2. Lote solo valido: RC 0.
reset_workspace
cat > "$TMP_DIR/data/accounts.dat" <<'DATA'
ACC-OK1|CUST-OK|BASIC|000000000000|0000|ACTIVE
ACC-OK2|CUST-OK|PREMIUM|000000600000|0030|ACTIVE
DATA
run_program 0
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-OK1|CUST-OK|BASIC|000000000000|0000|000000001000|000000000000|000000001000|NONE'
assert_contains "$TMP_DIR/output/fee_postings.dat" 'ACC-OK2|CUST-OK|PREMIUM|000000600000|0030|000000002500|000000000250|000000000000|MIN_BALANCE'
[[ "$(wc -l < "$TMP_DIR/output/rejected_accounts.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 3. Fichero de cuentas vacio: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/fee_postings.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de postings"
[[ "$(wc -l < "$TMP_DIR/output/rejected_accounts.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazos"

# 4. Falta el fichero de planes: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/fee_plans.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/fee_plans.dat'

# 5. Plan con cuota de transaccion de 7 digitos: RC 12.
reset_workspace
printf 'BASIC|000000001000|000000100000|0005|0000050|000000005000\n' > "$TMP_DIR/data/fee_plans.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'linea invalida en data/fee_plans.dat'

# 6. Plan duplicado: RC 12.
reset_workspace
cat > "$TMP_DIR/data/fee_plans.dat" <<'DATA'
BASIC|000000001000|000000100000|0005|00000050|000000005000
BASIC|000000002000|000000200000|0010|00000060|000000006000
DATA
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'plan duplicado en data/fee_plans.dat'

# 7. Demasiados planes: RC 12.
reset_workspace
for ((n = 1; n <= 21; n++)); do
  printf 'PLAN%03d|000000001000|000000100000|0005|00000050|000000005000\n' "$n"
done > "$TMP_DIR/data/fee_plans.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'demasiados planes en data/fee_plans.dat'

# 8. Falta el fichero de cuentas: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/accounts.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/accounts.dat'

# 9. Falta el directorio de salida: RC 12.
reset_workspace
printf 'ACC-OK|CUST-OK|BASIC|000000000000|0000|ACTIVE\n' > "$TMP_DIR/data/accounts.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/fee_postings.dat'

# 10. Capacidad de cuentas aceptadas: 501 cuentas -> RC 8.
reset_workspace
for ((n = 1; n <= 501; n++)); do
  printf 'CAP-%03d|CUST-CAP|BASIC|000000000000|0000|ACTIVE\n' "$n"
done > "$TMP_DIR/data/accounts.dat"
run_program 8
assert_contains "$TMP_DIR/output/rejected_accounts.dat" 'CAP-501|CAPACITY_EXCEEDED'
assert_contains "$TMP_DIR/stdout.txt" 'Cuentas validas: 0000000500'
assert_contains "$TMP_DIR/stdout.txt" 'Cuentas rechazadas: 0000000001'
[[ "$(wc -l < "$TMP_DIR/output/fee_postings.dat" | tr -d ' ')" -eq 501 ]] || fail "Capacidad de postings incorrecta"
[[ "$(wc -l < "$TMP_DIR/output/rejected_accounts.dat" | tr -d ' ')" -eq 2 ]] || fail "Rechazo por capacidad incorrecto"

printf 'FEEBILL: todas las pruebas automatizadas han finalizado correctamente.\n'
