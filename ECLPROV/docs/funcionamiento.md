# ECLPROV — funcionamiento

## Objetivo y alcance

ECLPROV es un prototipo batch que calcula provisiones ficticias de pérdida crediticia esperada (ECL) para préstamos a partir de parámetros de PD y LGD por etapa. Clasifica cada préstamo en etapa 1, 2 o 3 según los días vencidos y genera un fichero de provisiones y otro de préstamos rechazados. No constituye un modelo IFRS 9, no contabiliza provisiones ni se conecta con sistemas de gestión. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Abre y carga `data/ecl_parameters.dat`: como máximo una fila por etapa (`1`, `2` y `3`) con PD y LGD en puntos básicos. Las líneas vacías se ignoran. Si una línea no cumple el formato, un valor sale de rango, una etapa se repite o se supera la capacidad de la tabla, se detiene la ejecución con código `12`.
2. Abre `data/loan_exposures.dat` para lectura y `output/ecl_provisions.dat` y `output/rejected_loans.dat` para escritura, comprobando `FILE STATUS`.
3. Escribe las cabeceras de ambos ficheros de salida.
4. Lee cada línea de préstamos y comprueba que no está vacía y que contiene exactamente cinco campos delimitados por `|`.
5. Valida los campos en el orden descrito más abajo. El primer motivo aplicable es el que se informa.
6. Si el préstamo es válido, determina la etapa, comprueba duplicados en la tabla de identificadores aceptados y busca los parámetros de la etapa.
7. Si hay parámetros, calcula la exposición no cubierta, el importe ajustado por PD y la provisión, acumula los totales y escribe la línea en `ecl_provisions.dat`.
8. Si el préstamo es rechazado, escribe `LOAN_ID|REASON` en `rejected_loans.dat`.
9. Al terminar la lectura, cierra los ficheros, comprueba el estado de cierre y muestra un resumen con contadores, distribución por etapa y totales.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

## Formatos de entrada

### Parámetros de etapa

`data/ecl_parameters.dat` es texto delimitado por `|` sin cabecera y con exactamente tres campos por línea:

```text
STAGE|PD_BPS|LGD_BPS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `STAGE` | Un dígito | Valor `1`, `2` o `3`; único |
| `PD_BPS` | Exactamente 5 dígitos | Probabilidad de incumplimiento en puntos básicos; `0` a `10000` |
| `LGD_BPS` | Exactamente 5 dígitos | Severidad en caso de incumplimiento en puntos básicos; `0` a `10000` |

Los espacios exteriores se recortan antes de validar. Cualquier línea con separadores incorrectos, etapa fuera de rango, valores no numéricos o fuera de `0..10000`, o etapa duplicada provoca un error fatal con código `12`.

### Préstamos

`data/loan_exposures.dat` es texto delimitado por `|` sin cabecera y con exactamente cinco campos por línea:

```text
LOAN_ID|CUSTOMER_ID|DAYS_PAST_DUE|EAD|COLLATERAL
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `LOAN_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre préstamos aceptados |
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `DAYS_PAST_DUE` | Exactamente 4 dígitos | Días vencidos, entero no negativo `0000` a `9999` |
| `EAD` | Exactamente 12 dígitos | Exposición en céntimos; mayor que cero |
| `COLLATERAL` | Exactamente 12 dígitos | Colateral en céntimos; cero permitido; puede superar la EAD |

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `LOAN_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

## Clasificación por etapa y cálculo

La etapa se asigna exclusivamente con los días vencidos:

| Condición (`DAYS_PAST_DUE`) | Etapa |
|---|---|
| `0` | `1` |
| `1` a `89` | `2` |
| `90` o más | `3` |

A continuación se buscan los parámetros de la etapa en la tabla cargada. Si no existen, el préstamo se rechaza con `STAGE_NOT_CONFIGURED`; este rechazo no es fatal. Para un préstamo con parámetros:

```text
unsecured = max(EAD − COLLATERAL, 0)
pd_amount = (unsecured × PD_BPS + 5000) / 10000
ecl = (pd_amount × LGD_BPS + 5000) / 10000
```

La división es entera en céntimos; el sumando `5000` aplica redondeo al céntimo más próximo al dividir por `10000`. El importe de provisión puede quedar en `0` para exposiciones pequeñas.

## Formato de salida

`output/ecl_provisions.dat` incluye cabecera y una línea por préstamo aceptado:

```text
LOAN_ID|CUSTOMER_ID|STAGE|EAD_CENTS|COLLATERAL_CENTS|UNSECURED_CENTS|PD_BPS|LGD_BPS|ECL_CENTS
```

`STAGE` se escribe con un dígito; `EAD_CENTS`, `COLLATERAL_CENTS` y `UNSECURED_CENTS` con 12 dígitos; `PD_BPS` y `LGD_BPS` con 5 dígitos; `ECL_CENTS` con 18 dígitos. `output/rejected_loans.dat` contiene `LOAN_ID|REASON`.

El resumen por consola muestra el número de parámetros cargados, préstamos válidos y rechazados, distribución por etapa, EAD total, exposición no cubierta total y provisión total en céntimos.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_5_FIELDS`: número de separadores distinto de 4 o más de cinco campos.
3. `LOAN_ID_REQUIRED`, `LOAN_ID_TOO_LONG`, `LOAN_ID_CONTAINS_SPACES`.
4. `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`.
5. `DAYS_PAST_DUE_MUST_BE_4_DIGITS`.
6. `EAD_MUST_BE_12_DIGITS`, `EAD_MUST_BE_POSITIVE`.
7. `COLLATERAL_MUST_BE_12_DIGITS`.
8. `DUPLICATE_LOAN_ID`: identificador ya aceptado en una fila anterior.
9. `CAPACITY_EXCEEDED`: límite de 500 préstamos aceptados en la tabla de duplicados.
10. `STAGE_NOT_CONFIGURED`: no hay parámetros cargados para la etapa calculada.

## Límites de tablas y códigos de retorno

- Catálogo de parámetros: hasta 3 etapas (`1`, `2` y `3`). Una línea inválida o una etapa duplicada es un error fatal con código `12`.
- Tabla de préstamos aceptados para detección de duplicados: máximo 500. Si está llena y llega un préstamo nuevo, la fila se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`). La comprobación de duplicado se hace antes que la de capacidad.

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con uno o más préstamos rechazados |
| `8` | Se alcanzó el límite de 500 préstamos aceptados (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o parámetro inválido o duplicado en el catálogo |

## Correspondencia con los datos de ejemplo

Parámetros cargados:

| Etapa | PD (bps) | LGD (bps) |
|---:|---:|---:|
| `1` | 00050 | 00450 |
| `2` | 00200 | 00600 |
| `3` | 01000 | 00800 |

Resultados por préstamo aceptado:

| Préstamo | Cliente | Días | Etapa | EAD | Colateral | No cubierta | PD | LGD | ECL |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `LOAN-001` | `CUST-ALPHA` | 0 | 1 | 1000000 | 200000 | 800000 | 00050 | 00450 | 180 |
| `LOAN-002` | `CUST-BETA` | 15 | 2 | 2000000 | 500000 | 1500000 | 00200 | 00600 | 1800 |
| `LOAN-003` | `CUST-GAMMA` | 90 | 3 | 3000000 | 3500000 | 0 | 01000 | 00800 | 0 |
| `LOAN-004` | `CUST-DELTA` | 45 | 2 | 1500000 | 0 | 1500000 | 00200 | 00600 | 1800 |
| `LOAN-005` | `CUST-EPS` | 30 | 2 | 1 | 0 | 1 | 00200 | 00600 | 0 |

- `LOAN-001`: 800000 × 50 / 10000 = 4000; 4000 × 450 / 10000 = 180.
- `LOAN-002`: 1500000 × 200 / 10000 = 30000; 30000 × 600 / 10000 = 1800.
- `LOAN-003`: colateral superior a la EAD; exposición no cubierta 0 y provisión 0.
- `LOAN-004`: misma base no cubierta que `LOAN-002`; provisión 1800.
- `LOAN-005`: EAD de 1 céntimo; el redondeo deja PD y provisión en 0.
- Rechazos: `LOAN-006|EXPECTED_5_FIELDS`, `LOAN-007|EAD_MUST_BE_POSITIVE` y `LOAN-008|EXPECTED_5_FIELDS`.

Préstamos válidos: `5`; rechazados: `3`. Etapa 1: `1`; etapa 2: `3`; etapa 3: `1`. EAD total: `7500001` céntimos; exposición no cubierta total: `3800001` céntimos; provisión total: `3780` céntimos. La ejecución termina con código `4`.

## Consideraciones y límites

El modelo es una simplificación educativa. La etapa depende solo de los días vencidos; no hay criterios de deterioro significativo, información prospectiva, escenarios macroeconómicos ni múltiples horizontes. PD y LGD son fijos por etapa, sin curación, recuperaciones, garantías distintas del colateral ni descuento de flujos. Solo se maneja una medida monetaria en céntimos, sin divisas ni impuestos. No hay contabilización, ajuste por devengo, conciliación ni persistencia; las tablas tienen límites fijos (3 etapas y 500 préstamos aceptados). Este proyecto es una demostración educativa y no se ha probado en IBM z/OS ni en un entorno bancario de producción.
