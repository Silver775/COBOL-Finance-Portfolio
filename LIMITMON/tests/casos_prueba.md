# Casos de prueba — LIMITMON

Ejecuta `make test` desde el directorio `LIMITMON`. El script `tests/test_limitmon.sh` trabaja en un directorio temporal y no modifica los datos de ejemplo del repositorio ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

| Cliente | Grado | Límite (céntimos EUR) | Exposición (céntimos EUR) | Utilización (bps) | Estado |
|---|---|---:|---:|---:|---|
| `CUST-001` | `LOW` | `1000000` | `1152000` | `11520` | `OVER_LIMIT` |
| `CUST-002` | `MEDIUM` | `5000000` | `3270000` | `6540` | `WITHIN_LIMIT` |
| `CUST-003` | `HIGH` | `2000000` | `1040000` | `5200` | `WITHIN_LIMIT` |
| `CUST-004` | `LOW` | `500000` | `0` | `0` | `WITHIN_LIMIT` |

Rechazos:

```text
RATE|JPY|RATE_MUST_BE_POSITIVE
LIMIT|BAD-CUST|LIMIT_MUST_BE_POSITIVE
EXPOSURE|EXP-2026-007|UNKNOWN_CURRENCY
EXPOSURE|EXP-2026-008|UNKNOWN_CUSTOMER
EXPOSURE|EXP-2026-009|AMOUNT_MUST_BE_11_DIGITS
```

- Divisas cargadas: `4`; clientes cargados: `4`; exposiciones válidas: `6`; clientes por encima del límite: `1`; rechazos: `5`.
- Código de retorno de la ejecución: `4`.

Detalle de la agregación de `CUST-002`: `EXP-2026-003` aporta `2000000` céntimos EUR, `EXP-2026-004` aporta `1000000 × 1170000 / 1000000 = 1170000` y `EXP-2026-006` (divisa `eur` en minúsculas, normalizada a `EUR`) aporta `100000`; total `3270000` céntimos, que sobre un límite de `5000000` supone `6540` bps.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 4 divisas, 4 clientes, 6 exposiciones válidas y 36 rechazos | 4 filas de utilización, 36 rechazos (37 líneas con cabecera), RC `4` |
| Agregación y divisa | `CUST-001` con `600000` EUR + `600000` USD al `0920000` | Exposición `1152000`, utilización `11520`, `OVER_LIMIT` |
| Varias divisas y minúsculas | `CUST-002` con EUR, GBP y `eur` | Exposición `4170000`, utilización `8340`, `WITHIN_LIMIT` |
| Cliente sin exposición | `CUST-004` con grado `low` | Exposición `0`, utilización `0`, `WITHIN_LIMIT` |
| Tipo de cambio cero | `JPY|0000000` | `RATE|JPY|RATE_MUST_BE_POSITIVE` |
| Divisa duplicada | `EUR|1000000` repetido | `RATE|EUR|DUPLICATE_CURRENCY` |
| Divisa inválida | `EURO`, `E1R` | `RATE|...|INVALID_CURRENCY` |
| Tipo corto o no numérico | `SEK|92000`, `NOK|11700X0` | `RATE_MUST_BE_7_DIGITS` |
| Campos de divisa incorrectos | Campos extra o ausentes | `EXPECTED_2_FIELDS` |
| Límite cero | `BAD-CUST|LOW|000000000000` | `LIMIT_MUST_BE_POSITIVE` |
| Cliente duplicado | `CUST-001` repetido | `LIMIT|CUST-001|DUPLICATE_CUSTOMER_ID` |
| Identificador de cliente vacío, largo o con espacios | `|LOW|...`, 18 caracteres, `CUST 005` | `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES` |
| Grado inválido | `EXTREME`, `MEDIUMX` | `INVALID_RISK_GRADE` |
| Límite corto o no numérico | 11 dígitos, letra | `LIMIT_MUST_BE_12_DIGITS` |
| Campos de límite incorrectos | Campos extra o ausentes | `EXPECTED_3_FIELDS` |
| Exposición en divisa desconocida | `JPY` (tipo rechazado) | `EXPOSURE|EXP-007|UNKNOWN_CURRENCY` |
| Exposición de cliente desconocido | `CUST-999` | `EXPOSURE|EXP-008|UNKNOWN_CUSTOMER` |
| Importe de exposición corto, largo, no numérico o cero | 10 dígitos, `00000000000` | `AMOUNT_MUST_BE_11_DIGITS`, `AMOUNT_MUST_BE_POSITIVE` |
| Identificador de exposición vacío, largo o con espacios | Vacío, 18 caracteres, `EXP 013` | `EXPOSURE_ID_REQUIRED`, `EXPOSURE_ID_TOO_LONG`, `EXPOSURE_ID_CONTAINS_SPACES` |
| Cliente de exposición vacío, largo o con espacios | Vacío, 18 caracteres, `CUST 002` | `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES` |
| Divisa de exposición inválida | `EURO`, `E1R` | `INVALID_CURRENCY` |
| Campos de exposición incorrectos | Campos extra o ausentes | `EXPECTED_4_FIELDS` |
| Línea vacía | Línea en blanco en los tres ficheros | `EMPTY_RECORD` con `SOURCE` correspondiente |
| Lote sin rechazos ni excesos | 2 divisas, 2 clientes, 2 exposiciones dentro de límite | RC `0`, sin rechazos |
| Ficheros vacíos | Sin divisas, clientes ni exposiciones | Solo cabeceras, RC `0` |
| Desbordamiento de divisas | 51 divisas válidas (máximo 50) | `RATE|XBY|CAPACITY_EXCEEDED`, RC `8` |
| Desbordamiento de clientes | 201 clientes válidos (máximo 200) | `LIMIT|C00000000201|CAPACITY_EXCEEDED`, RC `8` |
| Fichero de divisas ausente | No existe `data/fx_rates.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |

En el lote mixto automatizado, la exposición `EXP-006` de `CUST-002` es `eur` por `1000000` céntimos, por lo que la exposición agregada de ese cliente es `4170000` céntimos y `8340` bps (distinta de la exposición de ejemplo del repositorio, donde `EXP-2026-006` es de `100000` céntimos).

## Comprobaciones manuales recomendadas

- Añadir una exposición que deje la utilización exactamente en `10000` bps (igual al límite) y comprobar que el estado es `WITHIN_LIMIT`.
- Añadir exposiciones con redondeo half-up en la conversión (por ejemplo, importes pequeños en USD) y revisar el céntimo resultante.
- Superar 50 divisas o 200 clientes para observar el RC `8` junto con rechazos o excesos, y confirmar la precedencia de códigos.
- Revisar el truncamiento de claves largas en `rejected_records.dat` a 16 caracteres.

Los datos, clientes, divisas y límites de estas pruebas son ficticios y no constituyen una evaluación de riesgo real ni una validación regulatoria. El proyecto no se ha probado en IBM z/OS.
