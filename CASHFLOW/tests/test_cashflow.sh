#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/CASHFLOW"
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
  cat > "$TMP_DIR/data/opening_balances.dat" <<'DATA'
ACC-001|EUR|000001000000
ACC-002|USD|000000500000
ACC-003|EUR|000000100000
DATA
  : > "$TMP_DIR/data/cash_items.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: saldos acumulados, descubiertos, fecha limite y rechazos.
reset_workspace
cat > "$TMP_DIR/data/cash_items.dat" <<'DATA'
CF-001|ACC-001|EUR|20270105|IN|000000250000
CF-002|ACC-001|EUR|20270110|OUT|000000500000
CF-003|ACC-001|EUR|20270115|OUT|000001000000
CF-004|ACC-002|USD|20270120|IN|000000100000
CF-005|ACC-002|USD|20270125|OUT|000000700000
CF-006|ACC-003|EUR|20270101|IN|000000000001
CF-007|ACC-999|EUR|20270101|IN|000000000100
CF-008|ACC-001|USD|20270101|IN|000000000100
CF-009|ACC-003|EUR|20261231|OUT|000000000050
CF-010|ACC-001|EUR|20261230|IN|000000000100
CF-011|ACC-001|EUR|20260230|IN|000000000100
CF-012|ACC-001|EUR|20270101|SIDEWAYS|000000000100
CF-013|ACC-001|EUR|20270101|IN|000000000000
CF-001|ACC-001|EUR|20270105|IN|000000000100
DATA
run_program 4
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'CF-001|ACC-001|EUR|20270105|IN|000000250000|000000001250000|OK'
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'CF-002|ACC-001|EUR|20270110|OUT|000000500000|000000000750000|OK'
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'CF-003|ACC-001|EUR|20270115|OUT|000001000000|000000000250000|OVERDRAFT'
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'CF-004|ACC-002|USD|20270120|IN|000000100000|000000000600000|OK'
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'CF-005|ACC-002|USD|20270125|OUT|000000700000|000000000100000|OVERDRAFT'
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'CF-006|ACC-003|EUR|20270101|IN|000000000001|000000000100001|OK'
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'CF-009|ACC-003|EUR|20261231|OUT|000000000050|000000000099951|OK'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'CF-007|ACCOUNT_NOT_FOUND'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'CF-008|CURRENCY_MISMATCH'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'CF-010|VALUE_DATE_BEFORE_PROCESS'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'CF-011|INVALID_VALUE_DATE'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'CF-012|INVALID_DIRECTION'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'CF-013|AMOUNT_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'CF-001|DUPLICATE_ITEM_ID'
assert_contains "$TMP_DIR/stdout.txt" 'Cuentas cargadas: 0003'
assert_contains "$TMP_DIR/stdout.txt" 'Movimientos validos: 0000000007'
assert_contains "$TMP_DIR/stdout.txt" 'Movimientos rechazados: 0000000007'
assert_contains "$TMP_DIR/stdout.txt" 'Entradas totales (centimos): 000000000000350001'
assert_contains "$TMP_DIR/stdout.txt" 'Salidas totales (centimos): 000000000002200050'
assert_contains "$TMP_DIR/stdout.txt" 'Cuentas en descubierto: 0002'
[[ "$(wc -l < "$TMP_DIR/output/cashflow_projection.dat" | tr -d ' ')" -eq 8 ]] || fail "Numero de movimientos validos incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_items.dat" | tr -d ' ')" -eq 8 ]] || fail "Numero de rechazos incorrecto"

# 2. Validaciones: normalizacion, recorte de espacios y todos los motivos.
reset_workspace
cat > "$TMP_DIR/data/cash_items.dat" <<'DATA'
  NORM-001  | ACC-001 | eur | 20270102 | in | 000000000010
NORM-002|ACC-001|EUR|20261231|OUT|000000000020

VF1|ACC-001|EUR|20270101|IN
VF2|ACC-001|EUR|20270101|IN|000000000100|EXTRA
|ACC-001|EUR|20270101|IN|000000000100
ID123456789012345|ACC-001|EUR|20270101|IN|000000000100
ID SPACE|ACC-001|EUR|20270101|IN|000000000100
V-NOACCT||EUR|20270101|IN|000000000100
V-LONGACCT|ACC12345678901234|EUR|20270101|IN|000000000100
V-SPACEACCT|ACC 001|EUR|20270101|IN|000000000100
V-BADCUR1|ACC-001|EU|20270101|IN|000000000100
V-BADCUR2|ACC-001|E1R|20270101|IN|000000000100
V-BADDATE|ACC-001|EUR|20260230|IN|000000000100
V-SHORTDATE|ACC-001|EUR|2027010|IN|000000000100
V-BEFORE|ACC-001|EUR|20261230|IN|000000000100
V-BADDIR|ACC-001|EUR|20270101|SIDEWAYS|000000000100
V-DIRLONG|ACC-001|EUR|20270101|INX|000000000100
V-SHORTAMT|ACC-001|EUR|20270101|IN|00000000010
V-ALPHAAMT|ACC-001|EUR|20270101|IN|00000000010X
V-ZEROAMT|ACC-001|EUR|20270101|IN|000000000000
V-NOTFOUND|ACC-999|EUR|20270101|IN|000000000100
V-MISMATCH|ACC-001|USD|20270101|IN|000000000100
NORM-001|ACC-001|EUR|20270102|IN|000000000010
DATA
run_program 4
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'NORM-001|ACC-001|EUR|20270102|IN|000000000010|000000001000010|OK'
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'NORM-002|ACC-001|EUR|20261231|OUT|000000000020|000000000999990|OK'
assert_contains "$TMP_DIR/output/rejected_items.dat" '|EMPTY_RECORD'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'VF1|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'VF2|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_items.dat" '|ITEM_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'ID12345678901234|ITEM_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'ID SPACE|ITEM_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-NOACCT|ACCOUNT_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-LONGACCT|ACCOUNT_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-SPACEACCT|ACCOUNT_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-BADCUR1|INVALID_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-BADCUR2|INVALID_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-BADDATE|INVALID_VALUE_DATE'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-SHORTDATE|INVALID_VALUE_DATE'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-BEFORE|VALUE_DATE_BEFORE_PROCESS'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-BADDIR|INVALID_DIRECTION'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-DIRLONG|INVALID_DIRECTION'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-SHORTAMT|AMOUNT_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-ALPHAAMT|AMOUNT_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-ZEROAMT|AMOUNT_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-NOTFOUND|ACCOUNT_NOT_FOUND'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'V-MISMATCH|CURRENCY_MISMATCH'
assert_contains "$TMP_DIR/output/rejected_items.dat" 'NORM-001|DUPLICATE_ITEM_ID'
assert_contains "$TMP_DIR/stdout.txt" 'Movimientos validos: 0000000002'
assert_contains "$TMP_DIR/stdout.txt" 'Movimientos rechazados: 0000000022'
assert_contains "$TMP_DIR/stdout.txt" 'Entradas totales (centimos): 000000000000000010'
assert_contains "$TMP_DIR/stdout.txt" 'Salidas totales (centimos): 000000000000000020'
assert_contains "$TMP_DIR/stdout.txt" 'Cuentas en descubierto: 0000'
[[ "$(wc -l < "$TMP_DIR/output/cashflow_projection.dat" | tr -d ' ')" -eq 3 ]] || fail "Numero de movimientos validos incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_items.dat" | tr -d ' ')" -eq 23 ]] || fail "Numero de rechazos incorrecto"

# 3. Lote solo valido con anio bisiesto: RC 0.
reset_workspace
printf '20240229\n' > "$TMP_DIR/data/process_date.dat"
printf 'ACC-LEAP|EUR|000000000000\n' > "$TMP_DIR/data/opening_balances.dat"
cat > "$TMP_DIR/data/cash_items.dat" <<'DATA'
LEAP-001|ACC-LEAP|EUR|20240229|IN|000000000100
LEAP-002|ACC-LEAP|EUR|20240301|OUT|000000000050
DATA
run_program 0
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'LEAP-001|ACC-LEAP|EUR|20240229|IN|000000000100|000000000000100|OK'
assert_contains "$TMP_DIR/output/cashflow_projection.dat" 'LEAP-002|ACC-LEAP|EUR|20240301|OUT|000000000050|000000000000050|OK'
[[ "$(wc -l < "$TMP_DIR/output/rejected_items.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 4. Fichero de movimientos vacio: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/cashflow_projection.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de proyeccion"
[[ "$(wc -l < "$TMP_DIR/output/rejected_items.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazos"

# 5. Falta la fecha de proceso: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/process_date.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/process_date.dat'

# 6. Fecha de proceso invalida: RC 12.
reset_workspace
printf '20260230\n' > "$TMP_DIR/data/process_date.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'fecha de proceso invalida'

# 7. Fecha de proceso vacia: RC 12.
reset_workspace
: > "$TMP_DIR/data/process_date.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'data/process_date.dat esta vacio'

# 8. Falta el fichero de saldos iniciales: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/opening_balances.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/opening_balances.dat'

# 9. Linea invalida de saldos iniciales: RC 12.
reset_workspace
printf 'ACC-001|EU|000001000000\n' > "$TMP_DIR/data/opening_balances.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'linea invalida en data/opening_balances.dat'

# 10. Cuenta duplicada en saldos iniciales: RC 12.
reset_workspace
cat > "$TMP_DIR/data/opening_balances.dat" <<'DATA'
ACC-001|EUR|000001000000
ACC-001|USD|000000500000
DATA
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'cuenta duplicada en data/opening_balances.dat'

# 11. Demasiadas cuentas iniciales: RC 12.
reset_workspace
for ((n = 1; n <= 101; n++)); do
  printf 'ACC-%03d|EUR|000000000000\n' "$n"
done > "$TMP_DIR/data/opening_balances.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'demasiadas cuentas en data/opening_balances.dat'

# 12. Falta el fichero de movimientos: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/cash_items.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/cash_items.dat'

# 13. Falta el directorio de salida: RC 12.
reset_workspace
printf 'CF-OK|ACC-001|EUR|20270101|IN|000000000100\n' > "$TMP_DIR/data/cash_items.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/cashflow_projection.dat'

# 14. Capacidad de movimientos aceptados: 501 movimientos -> RC 8.
reset_workspace
for ((n = 1; n <= 501; n++)); do
  printf 'CAP-%03d|ACC-001|EUR|20270101|IN|000000000001\n' "$n"
done > "$TMP_DIR/data/cash_items.dat"
run_program 8
assert_contains "$TMP_DIR/output/rejected_items.dat" 'CAP-501|CAPACITY_EXCEEDED'
assert_contains "$TMP_DIR/stdout.txt" 'Movimientos validos: 0000000500'
assert_contains "$TMP_DIR/stdout.txt" 'Movimientos rechazados: 0000000001'
[[ "$(wc -l < "$TMP_DIR/output/cashflow_projection.dat" | tr -d ' ')" -eq 501 ]] || fail "Capacidad de movimientos incorrecta"
[[ "$(wc -l < "$TMP_DIR/output/rejected_items.dat" | tr -d ' ')" -eq 2 ]] || fail "Rechazo por capacidad incorrecto"

printf 'CASHFLOW: todas las pruebas automatizadas han finalizado correctamente.\n'
