#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BINARY="$PROJECT_DIR/bin/TAXWITH"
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

write_standard_rates() {
  cat > "$TMP_DIR/data/withholding_rates.dat" <<'DATA'
DIVIDEND|DOMESTIC|01500
DIVIDEND|NON_RESIDENT|02500
INTEREST|DOMESTIC|02000
INTEREST|NON_RESIDENT|03000
ROYALTY|DOMESTIC|02000
ROYALTY|NON_RESIDENT|03000
DATA
}

reset_workspace() {
  rm -rf "$TMP_DIR/data" "$TMP_DIR/output"
  mkdir -p "$TMP_DIR/data" "$TMP_DIR/output"
  write_standard_rates
  : > "$TMP_DIR/data/income_payments.dat"
}

[[ -x "$BINARY" ]] || fail "No existe el ejecutable. Ejecuta make build primero."

# 1. Lote mixto: tasas estatutarias, tratado, normalizacion, redondeo half-up y rechazos.
reset_workspace
cat > "$TMP_DIR/data/income_payments.dat" <<'DATA'
PAY-A|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|00000
PAY-B|PAYEE-BETA|interest|000005000000|non_resident|01500
PAY-C|PAYEE-GAMMA|ROYALTY|000002000000|NON_RESIDENT|00000
PAY-D|PAYEE-ALPHA|DIVIDEND|000000000030|DOMESTIC|00000
PAY-E|PAYEE-EPS|INTEREST|000004000000|NON_RESIDENT|00000
PAY-F|PAYEE-ZETA|INTEREST|000001000000|DOMESTIC|00000
PAY-G|PAYEE-ETA|ROYALTY|000000000100|DOMESTIC|00000
PAY-H|PAYEE-THETA|INTEREST|000001000000|NON_RESIDENT|03000

PAY-FIELDS|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC
PAY-EXTRA|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|00000|EXTRA
|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|00000
PAY12345678901234|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|00000
PAY SPACE|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|00000
PAY-NOPAYEE||DIVIDEND|000010000000|DOMESTIC|00000
PAY-LONGPAYEE|PAYEE12345678|DIVIDEND|000010000000|DOMESTIC|00000
PAY-SPACEPAYEE|PAYEE ALPHA|DIVIDEND|000010000000|DOMESTIC|00000
PAY-BADTYPE|PAYEE-ALPHA|BOND|000010000000|DOMESTIC|00000
PAY-LONGTYPE|PAYEE-ALPHA|DIVIDENDEXTRA|000010000000|DOMESTIC|00000
PAY-SHORTG|PAYEE-ALPHA|DIVIDEND|00001000000|DOMESTIC|00000
PAY-ALPHAG|PAYEE-ALPHA|DIVIDEND|00001000000X|DOMESTIC|00000
PAY-ZEROG|PAYEE-ALPHA|DIVIDEND|000000000000|DOMESTIC|00000
PAY-BADRES|PAYEE-ALPHA|DIVIDEND|000010000000|FOREIGN|00000
PAY-SHORTR|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|0000
PAY-ALPHAR|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|0000X
PAY-HIGHR|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|10001
PAY-DOMTREATY|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|00001
PAY-EXCEED|PAYEE-ALPHA|INTEREST|000010000000|NON_RESIDENT|03500
PAY-A|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|00000
DATA
run_program 4
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-A|PAYEE-ALPHA|DIVIDEND|000010000000|DOMESTIC|01500|00000001500000|00000008500000'
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-B|PAYEE-BETA|INTEREST|000005000000|NON_RESIDENT|01500|00000000750000|00000004250000'
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-C|PAYEE-GAMMA|ROYALTY|000002000000|NON_RESIDENT|03000|00000000600000|00000001400000'
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-D|PAYEE-ALPHA|DIVIDEND|000000000030|DOMESTIC|01500|00000000000005|00000000000025'
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-E|PAYEE-EPS|INTEREST|000004000000|NON_RESIDENT|03000|00000001200000|00000002800000'
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-F|PAYEE-ZETA|INTEREST|000001000000|DOMESTIC|02000|00000000200000|00000000800000'
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-G|PAYEE-ETA|ROYALTY|000000000100|DOMESTIC|02000|00000000000020|00000000000080'
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-H|PAYEE-THETA|INTEREST|000001000000|NON_RESIDENT|03000|00000000300000|00000000700000'
assert_contains "$TMP_DIR/output/rejected_payments.dat" '|EMPTY_RECORD'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-FIELDS|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-EXTRA|EXPECTED_6_FIELDS'
assert_contains "$TMP_DIR/output/rejected_payments.dat" '|PAYMENT_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY1234567890123|PAYMENT_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY SPACE|PAYMENT_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-NOPAYEE|PAYEE_ID_REQUIRED'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-LONGPAYEE|PAYEE_ID_TOO_LONG'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-SPACEPAYEE|PAYEE_ID_CONTAINS_SPACES'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-BADTYPE|INVALID_INCOME_TYPE'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-LONGTYPE|INVALID_INCOME_TYPE'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-SHORTG|GROSS_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-ALPHAG|GROSS_MUST_BE_12_DIGITS'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-ZEROG|GROSS_MUST_BE_POSITIVE'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-BADRES|INVALID_RESIDENCY'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-SHORTR|TREATY_RATE_MUST_BE_5_DIGITS'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-ALPHAR|TREATY_RATE_MUST_BE_5_DIGITS'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-HIGHR|TREATY_RATE_OUT_OF_RANGE'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-DOMTREATY|TREATY_NOT_APPLICABLE'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-EXCEED|TREATY_RATE_EXCEEDS_STATUTORY'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-A|DUPLICATE_PAYMENT_ID'
assert_contains "$TMP_DIR/stdout.txt" 'Tasas cargadas: 0006'
assert_contains "$TMP_DIR/stdout.txt" 'Pagos validos: 0000000008'
assert_contains "$TMP_DIR/stdout.txt" 'Pagos rechazados: 0000000021'
assert_contains "$TMP_DIR/stdout.txt" 'Base total (centimos): 00000000000023000130'
assert_contains "$TMP_DIR/stdout.txt" 'Retencion total (centimos): 00000000000004550025'
assert_contains "$TMP_DIR/stdout.txt" 'Neto total (centimos): 00000000000018450105'
[[ "$(wc -l < "$TMP_DIR/output/withholding_postings.dat" | tr -d ' ')" -eq 9 ]] || fail "Numero de postings incorrecto"
[[ "$(wc -l < "$TMP_DIR/output/rejected_payments.dat" | tr -d ' ')" -eq 22 ]] || fail "Numero de rechazos incorrecto"

# 2. Tasa no configurada para una combinacion: rechazo NO_RATE_CONFIGURED y lineas vacias ignoradas.
reset_workspace
printf '\nDIVIDEND|DOMESTIC|01500\n' > "$TMP_DIR/data/withholding_rates.dat"
printf 'PAY-NORATE|PAYEE-ALPHA|INTEREST|000001000000|DOMESTIC|00000\n' > "$TMP_DIR/data/income_payments.dat"
run_program 4
assert_contains "$TMP_DIR/stdout.txt" 'Tasas cargadas: 0001'
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'PAY-NORATE|NO_RATE_CONFIGURED'
[[ "$(wc -l < "$TMP_DIR/output/withholding_postings.dat" | tr -d ' ')" -eq 1 ]] || fail "NO_RATE_CONFIGURED genero postings inesperados"

# 3. Lote solo valido: RC 0, redondeo hacia abajo y sin rechazos.
reset_workspace
cat > "$TMP_DIR/data/withholding_rates.dat" <<'DATA'
DIVIDEND|DOMESTIC|01500
DATA
cat > "$TMP_DIR/data/income_payments.dat" <<'DATA'
PAY-OK1|PAYEE-ALPHA|DIVIDEND|000000002500|DOMESTIC|00000
PAY-OK2|PAYEE-BETA|DIVIDEND|000000000001|DOMESTIC|00000
DATA
run_program 0
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-OK1|PAYEE-ALPHA|DIVIDEND|000000002500|DOMESTIC|01500|00000000000375|00000000002125'
assert_contains "$TMP_DIR/output/withholding_postings.dat" 'PAY-OK2|PAYEE-BETA|DIVIDEND|000000000001|DOMESTIC|01500|00000000000000|00000000000001'
[[ "$(wc -l < "$TMP_DIR/output/rejected_payments.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote valido genero rechazos inesperados"

# 4. Fichero de pagos vacio: solo cabeceras y RC 0.
reset_workspace
run_program 0
[[ "$(wc -l < "$TMP_DIR/output/withholding_postings.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de postings"
[[ "$(wc -l < "$TMP_DIR/output/rejected_payments.dat" | tr -d ' ')" -eq 1 ]] || fail "El lote vacio no genero solo la cabecera de rechazados"

# 5. Falta el fichero de tasas: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/withholding_rates.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/withholding_rates.dat'

# 6. Linea de tasa mal formada (tipo sin 5 digitos): RC 12.
reset_workspace
printf 'DIVIDEND|DOMESTIC|1500\n' > "$TMP_DIR/data/withholding_rates.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'linea invalida en data/withholding_rates.dat'

# 7. Tasa duplicada: RC 12.
reset_workspace
cat > "$TMP_DIR/data/withholding_rates.dat" <<'DATA'
DIVIDEND|DOMESTIC|01500
DIVIDEND|DOMESTIC|02000
DATA
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'tasa duplicada en data/withholding_rates.dat'

# 8. Falta el fichero de pagos: RC 12.
reset_workspace
rm -f "$TMP_DIR/data/income_payments.dat"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir data/income_payments.dat'

# 9. Falta el directorio de salida: RC 12.
reset_workspace
printf 'PAY-OK1|PAYEE-ALPHA|DIVIDEND|000000002500|DOMESTIC|00000\n' > "$TMP_DIR/data/income_payments.dat"
rm -rf "$TMP_DIR/output"
run_program 12
assert_contains "$TMP_DIR/stdout.txt" 'no se pudo abrir output/withholding_postings.dat'

# 10. Capacidad de pagos aceptados: 501 identificadores distintos -> RC 8.
reset_workspace
for ((n = 1; n <= 501; n++)); do
  printf 'CAP-%03d|PAYEE-ALPHA|DIVIDEND|000000000100|DOMESTIC|00000\n' "$n"
done > "$TMP_DIR/data/income_payments.dat"
run_program 8
assert_contains "$TMP_DIR/output/rejected_payments.dat" 'CAP-501|CAPACITY_EXCEEDED'
assert_contains "$TMP_DIR/stdout.txt" 'Pagos validos: 0000000500'
assert_contains "$TMP_DIR/stdout.txt" 'Pagos rechazados: 0000000001'
[[ "$(wc -l < "$TMP_DIR/output/withholding_postings.dat" | tr -d ' ')" -eq 501 ]] || fail "Capacidad de pagos aceptados incorrecta"
[[ "$(wc -l < "$TMP_DIR/output/rejected_payments.dat" | tr -d ' ')" -eq 2 ]] || fail "Rechazo por capacidad incorrecto"

printf 'TAXWITH: todas las pruebas automatizadas han finalizado correctamente.\n'
