#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export LC_ALL=C

BIN="bin/CLAIMTRACK"
INPUT="data/claims.dat"
OUTPUT="output/claims_status.dat"
BACKUP="$(mktemp)"
cp "$INPUT" "$BACKUP"

cleanup() {
  cp "$BACKUP" "$INPUT"
  rm -f "$BACKUP"
}
trap cleanup EXIT

if [[ ! -x "$BIN" ]]; then
  ./build.sh
fi

date_plus() {
  date -d "$1" +%Y%m%d
}

TODAY="$(date +%Y%m%d)"
YESTERDAY="$(date_plus 'yesterday')"
DUE_SOON="$(date_plus '+5 days')"
DUE_OPEN="$(date_plus '+6 days')"
OPEN_DATE="$(date_plus '-10 days')"

# Casos: vencido, umbral de cinco días, vence hoy, abierto, cerrado,
# fechas imposibles, estructura incorrecta, estado y longitud inválidos.
cat > "$INPUT" <<EOF
CLM-OVER|TX-001|$OPEN_DATE|$YESTERDAY|OPEN|DUPLICATE_CHARGE
CLM-SOON|TX-002|$OPEN_DATE|$DUE_SOON|OPEN|GOODS_NOT_RECEIVED
CLM-OPEN|TX-003|$OPEN_DATE|$DUE_OPEN|OPEN|REFUND_NOT_RECEIVED
CLM-CLOSE|TX-004|$OPEN_DATE|$YESTERDAY|CLOSED|CUSTOMER_CANCELLED
CLM-TODAY|TX-005|$OPEN_DATE|$TODAY|OPEN|DUE_TODAY
CLM-DATE|TX-006|$OPEN_DATE|20260230|OPEN|INVALID_CALENDAR_DATE
CLM-FIELDS|TX-007|$OPEN_DATE|$DUE_OPEN|OPEN
CLM-ORDER|TX-008|$DUE_OPEN|$OPEN_DATE|OPEN|DUE_BEFORE_OPEN
CLM-LEAP-OK|TX-009|20000228|20000229|OPEN|LEAP_YEAR
CLM-LEAP-BAD|TX-010|19000228|19000229|OPEN|NOT_LEAP_YEAR
CLM-STATUS|TX-011|$OPEN_DATE|$DUE_OPEN|PENDING|INVALID_STATUS
CLM-LONG-CLAIM-ID-123456|TX-012|$OPEN_DATE|$DUE_OPEN|OPEN|LONG_IDENTIFIER
CLM-EXTRA|TX-013|$OPEN_DATE|$DUE_OPEN|OPEN|EXTRA_FIELD|EXTRA
EOF

"$BIN"

grep -Fq 'CLM-OVER|TX-001|OVERDUE|' "$OUTPUT"
grep -Fq 'CLM-SOON|TX-002|DUE_SOON|' "$OUTPUT"
grep -Fq 'CLM-OPEN|TX-003|OPEN|' "$OUTPUT"
grep -Fq 'CLM-CLOSE|TX-004|CLOSED|' "$OUTPUT"
grep -Fq 'CLM-TODAY|TX-005|DUE_SOON|' "$OUTPUT"
grep -Fq 'CLM-DATE|TX-006|INVALID_DATE|        0|INVALID_DUE_DATE' "$OUTPUT"
grep -Fq 'CLM-FIELDS|TX-007|INVALID_RECORD|        0|EXPECTED_6_FIELDS' "$OUTPUT"
grep -Fq 'CLM-ORDER|TX-008|INVALID_RECORD|        0|DUE_BEFORE_OPEN' "$OUTPUT"
grep -Fq 'CLM-LEAP-OK|TX-009|OVERDUE|' "$OUTPUT"
grep -Fq 'CLM-LEAP-BAD|TX-010|INVALID_DATE|        0|INVALID_DUE_DATE' "$OUTPUT"
grep -Fq 'CLM-STATUS|TX-011|INVALID_RECORD|        0|INVALID_STATUS' "$OUTPUT"
grep -Fq 'CLM-LONG-CLAIM-ID-12|TX-012|INVALID_RECORD|        0|FIELD_LENGTH_OR_EMPTY' "$OUTPUT"
grep -Fq 'CLM-EXTRA|TX-013|INVALID_RECORD|        0|TOO_MANY_FIELDS' "$OUTPUT"
grep -Fq '|GOODS_NOT_RECEIVED' "$OUTPUT"

# El fichero vacío debe producir solo la cabecera y un resumen sin expedientes.
: > "$INPUT"
"$BIN"
[[ "$(wc -l < "$OUTPUT" | tr -d ' ')" == "1" ]]

# La entrada original se restaura mediante trap.
echo "OK: pruebas de integración CLAIMTRACK superadas."
