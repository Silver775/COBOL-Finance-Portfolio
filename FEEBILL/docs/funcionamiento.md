# FEEBILL — funcionamiento

## Objetivo y alcance

FEEBILL es un prototipo batch que calcula comisiones mensuales ficticias de cuentas a partir de un catálogo de planes tarifarios. Genera un fichero de liquidaciones con el desglose de la comisión y un fichero de cuentas rechazadas con su motivo. No cobra comisiones reales, no modifica cuentas ni se conecta con sistemas contables. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Abre y carga `data/fee_plans.dat` en una tabla de hasta 20 planes. Las líneas vacías se ignoran. Si una línea no cumple el formato, si un plan se repite o si se supera la capacidad de la tabla, se detiene la ejecución con código `12`.
2. Abre `data/accounts.dat` para lectura y `output/fee_postings.dat` y `output/rejected_accounts.dat` para escritura, comprobando `FILE STATUS`.
3. Escribe las cabeceras de ambos ficheros de salida.
4. Lee cada línea de cuentas y comprueba que no está vacía y que contiene exactamente seis campos delimitados por `|`.
5. Valida los campos en el orden descrito más abajo. El primer motivo aplicable es el que se informa.
6. Si la cuenta es válida, busca el plan en el catálogo, rechaza cuentas inactivas, comprueba duplicados en la tabla de identificadores aceptados y calcula la comisión.
7. Si la cuenta es aceptada, acumula los totales globales y escribe la línea en `fee_postings.dat`.
8. Si la cuenta es rechazada, escribe `ACCOUNT_ID|REASON` en `rejected_accounts.dat`.
9. Al terminar la lectura, cierra los ficheros, comprueba el estado de cierre y muestra un resumen con contadores e importes totales.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

## Formatos de entrada

### Planes tarifarios

`data/fee_plans.dat` es texto delimitado por `|` sin cabecera y con exactamente seis campos por línea:

```text
PLAN_ID|MONTHLY_FEE_CENTS|MIN_BALANCE_CENTS|INCLUDED_TXNS|TXN_FEE_CENTS|CAP_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `PLAN_ID` | 1 a 10 | Obligatorio, sin espacios interiores; único |
| `MONTHLY_FEE_CENTS` | Exactamente 12 dígitos | Cuota base mensual en céntimos |
| `MIN_BALANCE_CENTS` | Exactamente 12 dígitos | Saldo medio mínimo para exención, en céntimos |
| `INCLUDED_TXNS` | Exactamente 4 dígitos | Transacciones incluidas en la cuota base |
| `TXN_FEE_CENTS` | Exactamente 8 dígitos | Precio por transacción excedente, en céntimos |
| `CAP_CENTS` | Exactamente 12 dígitos | Tope máximo de la comisión total, en céntimos |

Los espacios exteriores de cada campo se recortan antes de validar. Los campos numéricos admiten solo dígitos y se interpretan como enteros no negativos. En el catálogo, cualquier línea con separadores incorrectos, longitud inválida o valor no numérico provoca un error fatal con código `12`.

### Cuentas

`data/accounts.dat` es texto delimitado por `|` sin cabecera y con exactamente seis campos por línea:

```text
ACCOUNT_ID|CUSTOMER_ID|PLAN_ID|AVG_BALANCE_CENTS|TXN_COUNT|STATUS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `ACCOUNT_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre cuentas aceptadas |
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `PLAN_ID` | 1 a 10 | Obligatorio, sin espacios interiores; debe existir en el catálogo |
| `AVG_BALANCE_CENTS` | Exactamente 12 dígitos | Saldo medio en céntimos |
| `TXN_COUNT` | Exactamente 4 dígitos | Número de transacciones del periodo |
| `STATUS` | `ACTIVE` o `INACTIVE` | Recortado y convertido a mayúsculas antes de comparar |

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `ACCOUNT_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

## Cálculo de la comisión

Para cada cuenta válida se localiza su plan y se calcula:

```text
excess_txns = max(TXN_COUNT − INCLUDED_TXNS, 0)
usage_fee = excess_txns × TXN_FEE_CENTS
subtotal = MONTHLY_FEE_CENTS + usage_fee
total_fee = min(subtotal, CAP_CENTS)
if AVG_BALANCE_CENTS >= MIN_BALANCE_CENTS:
    total_fee = 0
    waiver = MIN_BALANCE
else:
    waiver = NONE
```

Los campos `BASE_FEE_CENTS` y `USAGE_FEE_CENTS` del fichero de salida conservan los importes calculados antes del tope y de la exención. `TOTAL_FEE_CENTS` es el importe final tras aplicar el tope y, si corresponde, la exención por saldo medio. La exención se comprueba después del tope, de modo que una cuenta exenta siempre queda con total cero. Los totales globales de base y uso suman las columnas respectivas de todas las cuentas aceptadas; el total facturado suma los importes finales.

## Formato de salida

`output/fee_postings.dat` incluye cabecera y una línea por cuenta aceptada:

```text
ACCOUNT_ID|CUSTOMER_ID|PLAN_ID|AVG_BALANCE_CENTS|TXN_COUNT|BASE_FEE_CENTS|USAGE_FEE_CENTS|TOTAL_FEE_CENTS|WAIVER
```

Los importes se escriben con 12 dígitos y ceros a la izquierda; `TXN_COUNT` con 4 dígitos. `WAIVER` vale `MIN_BALANCE` o `NONE`. `output/rejected_accounts.dat` contiene `ACCOUNT_ID|REASON`.

El resumen por consola muestra el número de planes cargados, cuentas válidas, cuentas rechazadas, cuentas exentas, base total, uso total y facturado total en céntimos.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_6_FIELDS`: número de separadores distinto de 5 o más de seis campos.
3. `ACCOUNT_ID_REQUIRED`, `ACCOUNT_ID_TOO_LONG`, `ACCOUNT_ID_CONTAINS_SPACES`.
4. `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`.
5. `PLAN_ID_REQUIRED`, `PLAN_ID_TOO_LONG`, `PLAN_ID_CONTAINS_SPACES`.
6. `AVG_BALANCE_MUST_BE_12_DIGITS`.
7. `TXN_COUNT_MUST_BE_4_DIGITS`.
8. `INVALID_STATUS`.
9. `PLAN_NOT_FOUND`: el plan no existe en el catálogo.
10. `ACCOUNT_INACTIVE`: estado `INACTIVE`.
11. `DUPLICATE_ACCOUNT_ID`: identificador ya aceptado en una fila anterior.
12. `CAPACITY_EXCEEDED`: límite de 500 cuentas aceptadas en la tabla de duplicados.

## Límites de tablas y códigos de retorno

- Catálogo de planes: máximo 20. Una línea inválida, un plan duplicado o más de 20 planes detienen la ejecución con código `12`.
- Tabla de cuentas aceptadas para detección de duplicados: máximo 500. Si está llena y llega una cuenta nueva, la fila se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`). La comprobación de duplicado se hace antes que la de capacidad.

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con una o más cuentas rechazadas |
| `8` | Se alcanzó un límite de tabla de cuentas (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o plan inválido, duplicado o excesivo en el catálogo |

## Correspondencia con los datos de ejemplo

Planes cargados:

| Plan | Cuota base | Saldo mínimo | Incluidas | Uso unitario | Tope |
|---|---:|---:|---:|---:|---:|
| `BASIC` | 1000 | 100000 | 5 | 50 | 5000 |
| `PREMIUM` | 2500 | 500000 | 20 | 25 | 10000 |
| `SIMPLE` | 500 | 70000 | 3 | 100 | 2000 |

Resultados por cuenta aceptada:

| Cuenta | Cliente | Plan | Saldo medio | Transacciones | Base | Uso | Total | Exención |
|---|---|---|---:|---:|---:|---:|---:|---|
| `ACC-001` | `CUST-ALPHA` | `BASIC` | 250000 | 8 | 1000 | 150 | 0 | `MIN_BALANCE` |
| `ACC-002` | `CUST-BETA` | `PREMIUM` | 100000 | 25 | 2500 | 125 | 2625 | `NONE` |
| `ACC-003` | `CUST-GAMMA` | `SIMPLE` | 60000 | 10 | 500 | 700 | 1200 | `NONE` |
| `ACC-004` | `CUST-DELTA` | `BASIC` | 0 | 100 | 1000 | 4750 | 5000 | `NONE` |
| `ACC-007` | `CUST-ETA` | `PREMIUM` | 600000 | 21 | 2500 | 25 | 0 | `MIN_BALANCE` |
| `ACC-008` | `CUST-THETA` | `SIMPLE` | 10000 | 3 | 500 | 0 | 500 | `NONE` |

- `ACC-001`: 3 transacciones excedentes × 50 = 150 de uso; saldo medio 250000 ≥ 100000, luego total 0.
- `ACC-002`: 5 excedentes × 25 = 125; subtotal 2625, por debajo del tope 10000.
- `ACC-003`: 7 excedentes × 100 = 700; subtotal 1200, por debajo del tope 2000.
- `ACC-004`: 95 excedentes × 50 = 4750; subtotal 5750, limitado al tope 5000.
- `ACC-007`: 1 excedente × 25 = 25; saldo medio 600000 ≥ 500000, luego total 0.
- `ACC-008`: 3 transacciones, ninguna excedente; total 500.
- Rechazos: `ACC-005|ACCOUNT_INACTIVE` y `ACC-006|PLAN_NOT_FOUND`.

Base total: `8000` céntimos; uso total: `5750` céntimos; facturado total: `9325` céntimos. Cuentas válidas: `6`; rechazadas: `2`; exentas: `2`. La ejecución termina con código `4`.

## Consideraciones y límites

Solo se maneja una medida monetaria en céntimos, sin divisas, tipos de cambio ni impuestos. No hay prorrateo por altas o bajas dentro del periodo, intereses de descubierto, comisiones por inactividad ni integración contable. El periodo es una única ejecución mensual sin persistencia, auditoría ni control de concurrencia. Las tablas tienen límites fijos (20 planes y 500 cuentas aceptadas). Este proyecto es una demostración educativa y no se ha probado en IBM z/OS ni en un entorno bancario de producción.
