#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/PAYGUARD"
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
  : > "$TMP_DIR/data/payments.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote funcional: aceptación, reintento, conflicto y validaciones de campos/estructura.
reset_workspace
cat > "$TMP_DIR/data/payments.dat" <<'DATA'
TX0001|IDEMP-1|SHOP-01|000000002499|POSTED
TX0002|IDEMP-1|SHOP-01|000000002499|RETRY
TX0003|IDEMP-1|SHOP-02|000000002499|POSTED
TX0004|IDEMP-2|SHOP-02|000000010000|POSTED
TX0005|IDEMP-3|SHOP-02|000000000000|POSTED
TX0006|IDEMP-4|SHOP-02|ABCDEFGHIJKL|POSTED
TX0007|IDEMP-5|SHOP-02|000000000500|PENDING
TX0008|IDEMP-6|SHOP-02|000000000500
|IDEMP-7|SHOP-02|000000000500|POSTED
TX0010||SHOP-02|000000000500|POSTED
TX0011|IDEMP-9||000000000500|POSTED
TX0012|IDEMP-10|SHOP-02|000000000500|POSTED|EXTRA
TX1234567890123456789012345|IDEMP-11|SHOP-02|000000000500|POSTED

DATA
run_program 4
assert_contains "$TMP_DIR/stdout.txt" 'Registros leidos:'
assert_contains "$TMP_DIR/stdout.txt" 'Aceptadas:'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX0001|IDEMP-1|ACCEPTED|'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX0002|IDEMP-1|DUPLICATE|'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX0003|IDEMP-1|KEY_CONFLICT|'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX0005|IDEMP-3|INVALID|El importe debe ser mayor que cero'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX0008|IDEMP-6|INVALID|Formato incorrecto: cinco campos y longitudes validas'
assert_contains "$TMP_DIR/output/payment_screening.dat" '|IDEMP-7|INVALID|Identificador de transaccion vacio'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX0010||INVALID|Clave de idempotencia vacia'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX0011|IDEMP-9|INVALID|Identificador de comercio vacio'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX0012|IDEMP-10|INVALID|Formato incorrecto:'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX1234567890123456789012345|IDEMP-11|INVALID|Uno o mas campos superan su longitud maxima'
assert_contains "$TMP_DIR/output/payment_screening.dat" '||INVALID|Registro vacio'
[[ "$(grep -c '|ACCEPTED|' "$TMP_DIR/output/payment_screening.dat")" -eq 2 ]] || fail "Conteo ACCEPTED incorrecto"
[[ "$(grep -c '|DUPLICATE|' "$TMP_DIR/output/payment_screening.dat")" -eq 1 ]] || fail "Conteo DUPLICATE incorrecto"
[[ "$(grep -c '|KEY_CONFLICT|' "$TMP_DIR/output/payment_screening.dat")" -eq 1 ]] || fail "Conteo KEY_CONFLICT incorrecto"
[[ "$(grep -c '|INVALID|' "$TMP_DIR/output/payment_screening.dat")" -eq 10 ]] || fail "Conteo INVALID incorrecto"

# 2. Un lote vacio debe producir solo la cabecera y finalizar correctamente.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/payment_screening.dat")" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera"

# 3. La capacidad admite 3000 claves unicas y clasifica la siguiente como TABLE_FULL.
reset_workspace
awk 'BEGIN { for (i=1; i<=3001; i++) printf "TX%04d|KEY-%04d|SHOP-01|000000000001|POSTED\n", i, i }' \
  > "$TMP_DIR/data/payments.dat"
run_program 4
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX3000|KEY-3000|ACCEPTED|'
assert_contains "$TMP_DIR/output/payment_screening.dat" 'TX3001|KEY-3001|TABLE_FULL|'
assert_contains "$TMP_DIR/stdout.txt" 'Tabla completa:'

# 4. Una entrada inexistente debe terminar con RC=12 sin crear un resultado falso.
rm -rf "$TMP_DIR/data" "$TMP_DIR/output"
mkdir -p "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'ERROR: no se pudo abrir data/payments.dat.'

# 5. Si el directorio de salida no existe, el error de apertura devuelve RC=12.
mkdir -p "$TMP_DIR/data"
cp "$PROJECT_DIR/data/payments.dat" "$TMP_DIR/data/payments.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/payment_screening.dat.'

printf 'PAYGUARD: todas las pruebas automatizadas han finalizado correctamente.\n'
