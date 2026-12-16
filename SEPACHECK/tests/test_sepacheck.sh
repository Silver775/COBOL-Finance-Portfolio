#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/SEPACHECK"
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
  : > "$TMP_DIR/data/payment_orders.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: ordenes validas y todos los motivos de rechazo.
reset_workspace
cat > "$TMP_DIR/data/payment_orders.dat" <<'DATA'
ORD-OK1|ES9121000418450200051332|000000012500|EUR|FACT-2026-001|Proveedor Uno SL
ORD-OK2|ES2821000418450200051399|000000000001|EUR|FACT-2026-002|Proveedor Dos SL
ord-ok3|es9121000418450200051332|000000000250|EUR|FACT-2026-020|Proveedor Veintiuno SL
ORD-BADCHK|ES9121000418450200051333|000000009900|EUR|FACT-2026-003|Proveedor Tres SL
ORD-ZERO|ES9121000418450200051332|000000000000|EUR|FACT-2026-004|Proveedor Cuatro SL
ORD-USD|ES9121000418450200051332|000000001250|USD|FACT-2026-005|Proveedor Cinco SL
ORD-FIELDS|ES9121000418450200051332|000000001250|EUR|FACT-2026-006
ORD-EXTRA|ES9121000418450200051332|000000001250|EUR|FACT-2026-007|Proveedor Siete SL|EXTRA
ORD-ID-TOO-LONG-12345|ES9121000418450200051332|000000001250|EUR|FACT-2026-008|Proveedor Ocho SL
ORD-BADAMT|ES9121000418450200051332|00000000125X|EUR|FACT-2026-009|Proveedor Nueve SL
ORD-SHORTAMT|ES9121000418450200051332|12500|EUR|FACT-2026-010|Proveedor Diez SL
ORD-NONUM|ES9121000418XX0200051332|000000001250|EUR|FACT-2026-011|Proveedor Once SL
ORD-BADLEN|ES912100041845020005133|000000001250|EUR|FACT-2026-012|Proveedor Doce SL
ORD-FR|FR0000000000000000000000|000000001250|EUR|FACT-2026-013|Proveedor Trece SL
ORD-NOREF|ES9121000418450200051332|000000001250|EUR||Proveedor Catorce SL
ORD-NOBEN|ES9121000418450200051332|000000001250|EUR|FACT-2026-015|
ORD-CURRX|ES9121000418450200051332|000000001250|EURX|FACT-2026-016|Proveedor Dieciseis SL
ORD 17|ES9121000418450200051332|000000001250|EUR|FACT-2026-017|Proveedor Diecisiete SL
ORD-LONGREF|ES9121000418450200051332|000000001250|EUR|123456789012345678901234567890123456|Proveedor Dieciocho SL
ORD-LONGBEN|ES9121000418450200051332|000000001250|EUR|FACT-2026-019|12345678901234567890123456789012345678901

DATA
run_program 4
assert_contains "$TMP_DIR/stdout.txt" 'Ordenes validas:'
assert_contains "$TMP_DIR/stdout.txt" 'Ordenes rechazadas:'
assert_contains "$TMP_DIR/output/valid_orders.dat" 'ORD-OK1|ES9121000418450200051332|000000012500|EUR|FACT-2026-001|Proveedor Uno SL'
assert_contains "$TMP_DIR/output/valid_orders.dat" 'ORD-OK2|ES2821000418450200051399|000000000001|EUR|FACT-2026-002|Proveedor Dos SL'
assert_contains "$TMP_DIR/output/valid_orders.dat" 'ord-ok3|ES9121000418450200051332|000000000250|EUR|FACT-2026-020|Proveedor Veintiuno SL'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-BADCHK|ES9121000418450200051333|IBAN_CHECKSUM_FAILED'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-ZERO|ES9121000418450200051332|AMOUNT_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-USD|ES9121000418450200051332|UNSUPPORTED_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-FIELDS|ES9121000418450200051332|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-EXTRA|ES9121000418450200051332|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-ID-TOO-LONG-1234|ES9121000418450200051332|ORDER_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-BADAMT|ES9121000418450200051332|AMOUNT_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-SHORTAMT|ES9121000418450200051332|AMOUNT_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-NONUM|ES9121000418XX0200051332|IBAN_CONTAINS_INVALID_CHARACTERS'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-BADLEN|ES912100041845020005133|IBAN_LENGTH_INVALID'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-FR|FR0000000000000000000000|ONLY_ES_IBAN_SUPPORTED'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-NOREF|ES9121000418450200051332|REFERENCE_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-NOBEN|ES9121000418450200051332|BENEFICIARY_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-CURRX|ES9121000418450200051332|UNSUPPORTED_CURRENCY'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD 17|ES9121000418450200051332|ORDER_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-LONGREF|ES9121000418450200051332|REFERENCE_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_orders.dat" 'ORD-LONGBEN|ES9121000418450200051332|BENEFICIARY_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_orders.dat" '||EMPTY_RECORD'
[[ "$(wc -l < "$TMP_DIR/output/valid_orders.dat" | tr -d ' ')" -eq 4 ]] || fail "Numero de ordenes validas incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_orders.dat" | tr -d ' ')" -eq 19 ]] || fail "Numero de ordenes rechazadas incorrecto"
if grep -Fq 'ORD-ID-TOO-LONG' "$TMP_DIR/output/valid_orders.dat"; then
  fail "Un identificador demasiado largo se truncó y se aceptó"
fi

# 2. Un lote solo con ordenes validas termina con RC 0.
reset_workspace
cat > "$TMP_DIR/data/payment_orders.dat" <<'DATA'
ORD-OK1|ES9121000418450200051332|000000012500|EUR|FACT-2026-001|Proveedor Uno SL
ORD-OK2|ES2821000418450200051399|000000000001|EUR|FACT-2026-002|Proveedor Dos SL
DATA
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/valid_orders.dat" | tr -d ' ')" -eq 3 ]] || fail "El lote valido no genero tres lineas"
[[ "$(wc -l < "$TMP_DIR/output/rejected_orders.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 3. Un fichero vacio debe generar solo cabeceras y finalizar con RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/valid_orders.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de validos"
[[ "$(wc -l < "$TMP_DIR/output/rejected_orders.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazados"

# 4. Entrada inexistente: RC 12.
rm -rf "$TMP_DIR/data" "$TMP_DIR/output"
mkdir -p "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'ERROR: no se pudo abrir data/payment_orders.dat.'

# 5. Directorio de salida inexistente: RC 12.
mkdir -p "$TMP_DIR/data"
cp "$PROJECT_DIR/data/payment_orders.dat" "$TMP_DIR/data/payment_orders.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/valid_orders.dat.'

printf 'SEPACHECK: todas las pruebas automatizadas han finalizado correctamente.\n'
