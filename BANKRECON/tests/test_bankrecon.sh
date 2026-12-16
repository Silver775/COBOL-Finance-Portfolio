#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

BIN="bin/BANKRECON"
BANK_DATA="data/bank_movements.dat"
CORE_DATA="data/core_movements.dat"
BANK_BACKUP="$(mktemp)"
CORE_BACKUP="$(mktemp)"
LOG="$(mktemp)"
cp "$BANK_DATA" "$BANK_BACKUP"
cp "$CORE_DATA" "$CORE_BACKUP"
restore() {
  cp "$BANK_BACKUP" "$BANK_DATA"
  cp "$CORE_BACKUP" "$CORE_DATA"
  rm -f "$BANK_BACKUP" "$CORE_BACKUP" "$LOG"
}
trap restore EXIT

[[ -x "$BIN" ]] || { echo "Falta el ejecutable; ejecuta ./build.sh." >&2; exit 1; }

# Caso base: match, diferencia, solo banco, solo core, reverso y componentes.
"$BIN" > "$LOG"
grep -q '^B0001|MATCH|' output/reconciliation_report.dat
grep -q '^B0002|AMOUNT_MISMATCH|' output/reconciliation_report.dat
grep -q '^B0004|BANK_ONLY|' output/reconciliation_report.dat
grep -q '^C0005|CORE_ONLY|' output/reconciliation_report.dat
grep -q '^B0006|MATCH|' output/reconciliation_report.dat
grep -q '^B0007|PARTIAL_RECON|' output/reconciliation_report.dat
grep -q 'Reversiones banco: 000001' "$LOG"
grep -q 'Conciliaciones parciales: 000001' "$LOG"

# Una linea exactamente repetida se ignora y se cuenta; no duplica el neto.
head -n 1 "$BANK_DATA" >> "$BANK_DATA"
"$BIN" > "$LOG"
grep -q 'Lineas duplicadas exactas: 000001' "$LOG"

# Fechas imposibles y registros incompletos quedan en el informe de incidencias.
printf '%s\n' 'BADDATE|20260230|+000000000100|REF-BAD-DATE' 'BADROW|20261201|+000000000100' 'BAD ID|20261201|+000000000100|REF-BAD-ID' 'BADAMOUNT|20261201|000000000100|REF-BAD-AMOUNT' 'ID1234567890123456789|20261201|+000000000100|REF-OVERLONG-ID' 'VALIDREF|20261201|+000000000100|REFERENCE-123456789012345678901' >> "$BANK_DATA"
printf '%s\n' 'BADCORE|20261301|+000000000100|REF-BAD-CORE' >> "$CORE_DATA"
"$BIN" > "$LOG"
grep -q '^INVALID_ROW|BANK|BADDATE|' output/reconciliation_report.dat
grep -q '^INVALID_ROW|BANK|BADROW|' output/reconciliation_report.dat
grep -q '^INVALID_ROW|BANK|BAD ID|' output/reconciliation_report.dat
grep -q '^INVALID_ROW|BANK|BADAMOUNT|' output/reconciliation_report.dat
grep -q '^INVALID_ROW|BANK|ID1234567890123456789|' output/reconciliation_report.dat
grep -q '^INVALID_ROW|BANK|VALIDREF|20261201|+000000000100|REFERENCE-123456789012345678901' output/reconciliation_report.dat
grep -q '^INVALID_ROW|CORE|BADCORE|' output/reconciliation_report.dat
grep -q 'Registros invalidos: 000007' "$LOG"
if grep -q '^ID123456789012345678|' output/reconciliation_report.dat; then
  echo 'FAIL: un identificador demasiado largo se trunco y se trato como valido' >&2
  exit 1
fi

# Una reversión que compensa un cargo se compara por su neto agregado.
# El escenario B0006 del juego base ya verifica esta regla.

# Al superar la capacidad, el lote debe fallar y no dejar un informe antiguo.
: > "$BANK_DATA"
for ((n=1; n<=2001; n++)); do
  printf 'CAP%04d|20261201|+000000000001|CAP-REF-%04d\n' "$n" "$n" >> "$BANK_DATA"
done
set +e
"$BIN" > "$LOG" 2>&1
RC=$?
set -e
[[ "$RC" -eq 8 ]]
[[ ! -s output/reconciliation_report.dat ]]

echo 'BANKRECON: todas las pruebas de integracion han pasado.'
