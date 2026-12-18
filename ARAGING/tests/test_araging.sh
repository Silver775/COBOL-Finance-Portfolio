#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/ARAGING"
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
  : > "$TMP_DIR/data/open_invoices.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: limites de tramos, agregacion por cliente, recorte de espacios y rechazos.
reset_workspace
cat > "$TMP_DIR/data/open_invoices.dat" <<'DATA'
INV-A1|CUST-A|20270115|000001000000
INV-A2|CUST-A|20261231|000000100000
INV-A3|CUST-A|20261230|000000010000
INV-B1|CUST-B|20261201|000000020000
INV-B2|CUST-B|20261130|000000030000
INV-C1|CUST-C|20261101|000000040000
INV-C2|CUST-C|20261031|000000050000
INV-A4|CUST-A|20261002|000000005000
INV-B3|CUST-B|20261001|000000006000
INV-D1|CUST-D|20260801|000000007000
  INV-D2  | CUST-D | 20250101 | 000000000008 

INV-FIELDS|CUST-A|20261231
INV-EXTRA|CUST-A|20261231|000000000100|EXTRA
|CUST-A|20261231|000000000100
INV12345678901234|CUST-A|20261231|000000000100
INV SPACE|CUST-A|20261231|000000000100
INV-NOCUST||20261231|000000000100
INV-LONGCUST|CUST123456789|20261231|000000000100
INV-SPACECUST|CUST A|20261231|000000000100
INV-BADDATE|CUST-A|20260230|000000000100
INV-SHORTDATE|CUST-A|2026123|000000000100
INV-BADDATE2|CUST-A|20261301|000000000100
INV-SHORTA|CUST-A|20261231|00000000100
INV-ALPHAA|CUST-A|20261231|00000000100X
INV-ZEROA|CUST-A|20261231|000000000000
INV-A1|CUST-A|20261231|000000000100
DATA
run_program 4
assert_contains "$TMP_DIR/output/aging_by_customer.dat" 'CUST-A|000000001100000|000000000010000|000000000000000|000000000005000|000000000000000|000000001115000|4'
assert_contains "$TMP_DIR/output/aging_by_customer.dat" 'CUST-B|000000000000000|000000000020000|000000000030000|000000000000000|000000000006000|000000000056000|3'
assert_contains "$TMP_DIR/output/aging_by_customer.dat" 'CUST-C|000000000000000|000000000000000|000000000040000|000000000050000|000000000000000|000000000090000|2'
assert_contains "$TMP_DIR/output/aging_by_customer.dat" 'CUST-D|000000000000000|000000000000000|000000000000000|000000000000000|000000000007008|000000000007008|2'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" '|EMPTY_RECORD'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-FIELDS|EXPECTED_4_FIELDS'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-EXTRA|EXPECTED_4_FIELDS'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" '|INVOICE_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV1234567890123|INVOICE_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV SPACE|INVOICE_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-NOCUST|CUSTOMER_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-LONGCUST|CUSTOMER_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-SPACECUST|CUSTOMER_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-BADDATE|INVALID_DUE_DATE'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-SHORTDATE|INVALID_DUE_DATE'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-BADDATE2|INVALID_DUE_DATE'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-SHORTA|OUTSTANDING_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-ALPHAA|OUTSTANDING_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-ZEROA|OUTSTANDING_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'INV-A1|DUPLICATE_INVOICE_ID'
assert_contains "$TMP_DIR/stdout.txt" 'Facturas validas: 0000000011'
assert_contains "$TMP_DIR/stdout.txt" 'Facturas rechazadas: 0000000016'
assert_contains "$TMP_DIR/stdout.txt" 'Clientes con saldo: 0004'
assert_contains "$TMP_DIR/stdout.txt" 'Saldo total pendiente (centimos): 00000000000001268008'
[[ "$(wc -l < "$TMP_DIR/output/aging_by_customer.dat" | tr -d ' ')" -eq 5 ]] || fail "Numero de clientes incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_invoices.dat" | tr -d ' ')" -eq 17 ]] || fail "Numero de rechazos incorrecto"

# 2. Anio bisiesto y lote solo valido: RC 0.
reset_workspace
printf '20240229\n' > "$TMP_DIR/data/process_date.dat"
cat > "$TMP_DIR/data/open_invoices.dat" <<'DATA'
INV-LEAP1|CUST-LEAP|20240228|000000000100
INV-LEAP2|CUST-LEAP|20240229|000000000200
DATA
run_program 0
assert_contains "$TMP_DIR/output/aging_by_customer.dat" 'CUST-LEAP|000000000000200|000000000000100|000000000000000|000000000000000|000000000000000|000000000000300|2'
[[ "$(wc -l < "$TMP_DIR/output/rejected_invoices.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 3. Fichero de facturas vacio: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/aging_by_customer.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de aging"
[[ "$(wc -l < "$TMP_DIR/output/rejected_invoices.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazados"

# 4. Falta la fecha de proceso: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/process_date.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/process_date.dat'

# 5. Fecha de proceso invalida: RC 12.
reset_workspace
printf '20260230\n' > "$TMP_DIR/data/process_date.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'fecha de proceso invalida'

# 6. Fichero de fecha de proceso vacio: RC 12.
reset_workspace
: > "$TMP_DIR/data/process_date.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'data/process_date.dat esta vacio'

# 7. Falta el fichero de facturas: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/open_invoices.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/open_invoices.dat'

# 8. Falta el directorio de salida: RC 12.
reset_workspace
printf 'INV-OK1|CUST-OK|20261231|000000000100\n' > "$TMP_DIR/data/open_invoices.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/aging_by_customer.dat'

# 9. Capacidad de clientes: 101 clientes distintos -> RC 8.
reset_workspace
for ((n = 1; n <= 101; n++)); do
  printf 'CAP-%03d|C%03d|20261231|000000000100\n' "$n" "$n"
done > "$TMP_DIR/data/open_invoices.dat"
run_program 8
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'CAP-101|CAPACITY_EXCEEDED'
assert_contains "$TMP_DIR/stdout.txt" 'Facturas validas: 0000000100'
assert_contains "$TMP_DIR/stdout.txt" 'Facturas rechazadas: 0000000001'
assert_contains "$TMP_DIR/stdout.txt" 'Clientes con saldo: 0100'
[[ "$(wc -l < "$TMP_DIR/output/aging_by_customer.dat" | tr -d ' ')" -eq 101 ]] || fail "Capacidad de clientes incorrecta"
[[ "$(wc -l < "$TMP_DIR/output/rejected_invoices.dat" | tr -d ' ')" -eq 2 ]] || fail "Rechazo por capacidad de clientes incorrecto"

# 10. Capacidad de facturas aceptadas: 501 facturas del mismo cliente -> RC 8.
reset_workspace
for ((n = 1; n <= 501; n++)); do
  printf 'FAC-%03d|CUST-CAP|20261231|000000000100\n' "$n"
done > "$TMP_DIR/data/open_invoices.dat"
run_program 8
assert_contains "$TMP_DIR/output/rejected_invoices.dat" 'FAC-501|CAPACITY_EXCEEDED'
assert_contains "$TMP_DIR/output/aging_by_customer.dat" 'CUST-CAP|000000000050000|000000000000000|000000000000000|000000000000000|000000000000000|000000000050000|500'
assert_contains "$TMP_DIR/stdout.txt" 'Facturas validas: 0000000500'
assert_contains "$TMP_DIR/stdout.txt" 'Facturas rechazadas: 0000000001'
assert_contains "$TMP_DIR/stdout.txt" 'Clientes con saldo: 0001'
[[ "$(wc -l < "$TMP_DIR/output/aging_by_customer.dat" | tr -d ' ')" -eq 2 ]] || fail "Agregacion de facturas por cliente incorrecta"
[[ "$(wc -l < "$TMP_DIR/output/rejected_invoices.dat" | tr -d ' ')" -eq 2 ]] || fail "Rechazo por capacidad de facturas incorrecto"

printf 'ARAGING: todas las pruebas automatizadas han finalizado correctamente.\n'
