#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/ECLPROV"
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
  cat > "$TMP_DIR/data/ecl_parameters.dat" <<'DATA'
1|00050|00450
2|00200|00600
3|01000|00800
DATA
  : > "$TMP_DIR/data/loan_exposures.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: etapas, exposicion no cubierta, redondeo y rechazos.
reset_workspace
cat > "$TMP_DIR/data/loan_exposures.dat" <<'DATA'
LOAN-001|CUST-ALPHA|0000|000001000000|000000200000
LOAN-002|CUST-BETA|0015|000002000000|000000500000
LOAN-003|CUST-GAMMA|0090|000003000000|000003500000
LOAN-004|CUST-DELTA|0045|000001500000|000000000000
LOAN-005|CUST-EPS|0030|000000000001|000000000000
LOAN-009|CUST-IOTA|0001|000000001000|000000000000
LOAN-010|CUST-KAPPA|0089|000000001000|000000000000
LOAN-011|CUST-LAMBDA|0090|000000001000|000000000000

LOAN-D1|CUST-D|0000|000001000000
LOAN-D2|CUST-D|0000|000001000000|000000000000|EXTRA
|CUST-D|0000|000001000000|000000000000
LOAN12345678901234|CUST-D|0000|000001000000|000000000000
LOAN SPACE|CUST-D|0000|000001000000|000000000000
LOAN-D3||0000|000001000000|000000000000
LOAN-D4|CUST123456789|0000|000001000000|000000000000
LOAN-D5|CUST D|0000|000001000000|000000000000
LOAN-D6|CUST-D|000|000001000000|000000000000
LOAN-D7|CUST-D|00A0|000001000000|000000000000
LOAN-D8|CUST-D|0000|00000100000|000000000000
LOAN-D9|CUST-D|0000|00000100000X|000000000000
LOAN-D10|CUST-D|0000|000000000000|000000000000
LOAN-D11|CUST-D|0000|000001000000|00000000000
LOAN-D12|CUST-D|0000|000001000000|00000000000X
LOAN-001|CUST-D|0000|000001000000|000000000000
DATA
run_program 4
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-001|CUST-ALPHA|1|000001000000|000000200000|000000800000|00050|00450|000000000000000180'
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-002|CUST-BETA|2|000002000000|000000500000|000001500000|00200|00600|000000000000001800'
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-003|CUST-GAMMA|3|000003000000|000003500000|000000000000|01000|00800|000000000000000000'
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-004|CUST-DELTA|2|000001500000|000000000000|000001500000|00200|00600|000000000000001800'
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-005|CUST-EPS|2|000000000001|000000000000|000000000001|00200|00600|000000000000000000'
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-009|CUST-IOTA|2|000000001000|000000000000|000000001000|00200|00600|000000000000000001'
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-010|CUST-KAPPA|2|000000001000|000000000000|000000001000|00200|00600|000000000000000001'
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-011|CUST-LAMBDA|3|000000001000|000000000000|000000001000|01000|00800|000000000000000008'
assert_contains "$TMP_DIR/output/rejected_loans.dat" '|EMPTY_RECORD'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D1|EXPECTED_5_FIELDS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D2|EXPECTED_5_FIELDS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" '|LOAN_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN123456789012|LOAN_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN SPACE|LOAN_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D3|CUSTOMER_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D4|CUSTOMER_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D5|CUSTOMER_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D6|DAYS_PAST_DUE_MUST_BE_4_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D7|DAYS_PAST_DUE_MUST_BE_4_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D8|EAD_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D9|EAD_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D10|EAD_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D11|COLLATERAL_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-D12|COLLATERAL_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-001|DUPLICATE_LOAN_ID'
assert_contains "$TMP_DIR/stdout.txt" 'Parametros cargados: 0003'
assert_contains "$TMP_DIR/stdout.txt" 'Prestamos validos: 0000000008'
assert_contains "$TMP_DIR/stdout.txt" 'Prestamos rechazados: 0000000017'
assert_contains "$TMP_DIR/stdout.txt" 'Etapa 1: 0001'
assert_contains "$TMP_DIR/stdout.txt" 'Etapa 2: 0005'
assert_contains "$TMP_DIR/stdout.txt" 'Etapa 3: 0002'
assert_contains "$TMP_DIR/stdout.txt" 'EAD total (centimos): 000000000007503001'
assert_contains "$TMP_DIR/stdout.txt" 'Exposicion no cubierta total (centimos): 000000000003803001'
assert_contains "$TMP_DIR/stdout.txt" 'Provision total (centimos): 000000000000003790'
[[ "$(wc -l < "$TMP_DIR/output/ecl_provisions.dat" | tr -d ' ')" -eq 9 ]] || fail "Numero de provisiones incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_loans.dat" | tr -d ' ')" -eq 18 ]] || fail "Numero de rechazos incorrecto"

# 2. Lote solo valido: RC 0.
reset_workspace
cat > "$TMP_DIR/data/loan_exposures.dat" <<'DATA'
LOAN-OK1|CUST-OK|0000|000001000000|000000200000
LOAN-OK2|CUST-OK|0090|000001000000|000000000000
DATA
run_program 0
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-OK1|CUST-OK|1|000001000000|000000200000|000000800000|00050|00450|000000000000000180'
assert_contains "$TMP_DIR/output/ecl_provisions.dat" 'LOAN-OK2|CUST-OK|3|000001000000|000000000000|000001000000|01000|00800|000000000000008000'
[[ "$(wc -l < "$TMP_DIR/output/rejected_loans.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 3. Fichero de prestamos vacio: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/ecl_provisions.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de provisiones"
[[ "$(wc -l < "$TMP_DIR/output/rejected_loans.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazos"

# 4. Falta el fichero de parametros: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/ecl_parameters.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/ecl_parameters.dat'

# 5. Parametro con PD de 4 digitos: RC 12.
reset_workspace
printf '1|0050|00450\n' > "$TMP_DIR/data/ecl_parameters.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'linea invalida en data/ecl_parameters.dat'

# 6. Etapa duplicada: RC 12.
reset_workspace
cat > "$TMP_DIR/data/ecl_parameters.dat" <<'DATA'
1|00050|00450
1|00100|00500
DATA
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'etapa duplicada en data/ecl_parameters.dat'

# 7. Etapa sin parametro configurado: RC 4.
reset_workspace
printf '1|00050|00450\n' > "$TMP_DIR/data/ecl_parameters.dat"
printf 'LOAN-NOSTAGE|CUST-OK|0010|000001000000|000000000000\n' > "$TMP_DIR/data/loan_exposures.dat"
run_program 4
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'LOAN-NOSTAGE|STAGE_NOT_CONFIGURED'

# 8. Falta el fichero de prestamos: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/loan_exposures.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/loan_exposures.dat'

# 9. Falta el directorio de salida: RC 12.
reset_workspace
printf 'LOAN-OK|CUST-OK|0000|000001000000|000000000000\n' > "$TMP_DIR/data/loan_exposures.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/ecl_provisions.dat'

# 10. Capacidad de prestamos aceptados: 501 prestamos -> RC 8.
reset_workspace
for ((n = 1; n <= 501; n++)); do
  printf 'CAP-%03d|CUST-CAP|0000|000000000100|000000000000\n' "$n"
done > "$TMP_DIR/data/loan_exposures.dat"
run_program 8
assert_contains "$TMP_DIR/output/rejected_loans.dat" 'CAP-501|CAPACITY_EXCEEDED'
assert_contains "$TMP_DIR/stdout.txt" 'Prestamos validos: 0000000500'
assert_contains "$TMP_DIR/stdout.txt" 'Prestamos rechazados: 0000000001'
assert_contains "$TMP_DIR/stdout.txt" 'Etapa 1: 0500'
[[ "$(wc -l < "$TMP_DIR/output/ecl_provisions.dat" | tr -d ' ')" -eq 501 ]] || fail "Capacidad de provisiones incorrecta"
[[ "$(wc -l < "$TMP_DIR/output/rejected_loans.dat" | tr -d ' ')" -eq 2 ]] || fail "Rechazo por capacidad incorrecto"

printf 'ECLPROV: todas las pruebas automatizadas han finalizado correctamente.\n'
