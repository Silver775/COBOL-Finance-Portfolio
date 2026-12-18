# STLMTNET — funcionamiento

## Objetivo y alcance

STLMTNET es un prototipo batch que netea obligaciones de pago ficticias por contraparte y divisa. Cada línea de entrada representa un importe a cobrar (`RECEIVE`) o a pagar (`PAY`) frente a una contraparte; el programa acumula ambos lados por par contraparte/divisa, calcula la posición neta y publica un fichero de posiciones y otro de obligaciones rechazadas. No ejecuta pagos, no liquida operaciones y no se conecta con ningún sistema de tesorería. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Abre `data/obligations.dat` para lectura y `output/net_positions.dat` y `output/rejected_obligations.dat` para escritura, comprobando `FILE STATUS`.
2. Escribe las cabeceras de ambos ficheros de salida.
3. Lee cada línea de obligaciones y comprueba que no está vacía y que contiene exactamente cinco campos delimitados por `|`.
4. Valida los campos en el orden descrito más abajo. El primer motivo aplicable es el que se informa.
5. Si la obligación es válida, la acumula en la posición de su contraparte y divisa (creando la posición si es la primera) y registra su identificador como visto.
6. Si la obligación es rechazada, escribe `OBLIGATION_ID|REASON` en `rejected_obligations.dat`.
7. Al terminar la lectura, recorre las posiciones en orden de primera aparición, calcula la dirección neta y escribe una línea por posición.
8. Cierra los ficheros, comprueba el estado de cierre y muestra un resumen con contadores.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

## Formato de entrada

`data/obligations.dat` es texto delimitado por `|` sin cabecera y con exactamente cinco campos por línea:

```text
OBLIGATION_ID|COUNTERPARTY_ID|CURRENCY|DIRECTION|AMOUNT_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `OBLIGATION_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre obligaciones aceptadas |
| `COUNTERPARTY_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `CURRENCY` | 3 letras | Se normaliza a mayúsculas |
| `DIRECTION` | `RECEIVE` o `PAY` | Sin distinguir mayúsculas; se normaliza a mayúsculas |
| `AMOUNT_CENTS` | Exactamente 12 dígitos | Mayor que cero; importe en céntimos |

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `OBLIGATION_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

## Neteo y formato de salida

- Cada par `(COUNTERPARTY_ID, CURRENCY)` forma una posición independiente.
- `RECEIVABLE_CENTS` acumula los importes de obligaciones `RECEIVE`; `PAYABLE_CENTS` acumula los de obligaciones `PAY`.
- La posición neta se calcula al final:

```text
si RECEIVABLE_CENTS > PAYABLE_CENTS  -> NET_DIRECTION = RECEIVE, NET_CENTS = RECEIVABLE - PAYABLE
si PAYABLE_CENTS > RECEIVABLE_CENTS  -> NET_DIRECTION = PAY,     NET_CENTS = PAYABLE - RECEIVABLE
si ambos son iguales                 -> NET_DIRECTION = FLAT,    NET_CENTS = 0
```

- No se compensan divisas distintas ni contrapartes distintas.
- Las posiciones se emiten en el orden en que aparecieron por primera vez en el fichero de entrada.

`output/net_positions.dat` incluye cabecera y una línea por posición:

```text
COUNTERPARTY_ID|CURRENCY|RECEIVABLE_CENTS|PAYABLE_CENTS|NET_DIRECTION|NET_CENTS|OBLIGATION_COUNT
```

Los importes (`RECEIVABLE_CENTS`, `PAYABLE_CENTS`, `NET_CENTS`) se escriben con 15 dígitos y ceros a la izquierda. `OBLIGATION_COUNT` se escribe sin ceros a la izquierda. `CURRENCY` y `NET_DIRECTION` se emiten en mayúsculas. `output/rejected_obligations.dat` contiene `OBLIGATION_ID|REASON`.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_5_FIELDS`: número de separadores distinto de 4 o más de cinco campos.
3. `OBLIGATION_ID_REQUIRED`, `OBLIGATION_ID_TOO_LONG`, `OBLIGATION_ID_CONTAINS_SPACES`.
4. `COUNTERPARTY_ID_REQUIRED`, `COUNTERPARTY_ID_TOO_LONG`, `COUNTERPARTY_ID_CONTAINS_SPACES`.
5. `INVALID_CURRENCY`: longitud distinta de 3 o caracteres no alfabéticos.
6. `INVALID_DIRECTION`: distinta de `RECEIVE` o `PAY`.
7. `AMOUNT_MUST_BE_12_DIGITS`, `AMOUNT_MUST_BE_POSITIVE`.
8. `DUPLICATE_OBLIGATION_ID`: identificador ya aceptado en una fila anterior.
9. `CAPACITY_EXCEEDED`: límite de 500 obligaciones aceptadas o 100 posiciones contraparte/divisa.

## Límites de tablas y códigos de retorno

- Tabla de obligaciones aceptadas para detección de duplicados: máximo 500.
- Tabla de posiciones contraparte/divisa: máximo 100.
- Si se supera cualquiera de los límites, la fila afectada se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`).

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con una o más obligaciones rechazadas |
| `8` | Se alcanzó un límite de tabla (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros |

## Correspondencia con los datos de ejemplo

Con las ocho líneas de ejemplo (siete obligaciones válidas y una rechazada):

- `CP-ALPHA|EUR`: `RECEIVE` 15 000 000, `PAY` 5 000 000, neto `RECEIVE` 10 000 000, 2 obligaciones.
- `CP-ALPHA|USD`: `PAY` 3 000 000, neto `PAY` 3 000 000, 1 obligación.
- `CP-BETA|EUR`: `RECEIVE` 2 000 000, `PAY` 2 000 000, neto `FLAT` 0, 2 obligaciones.
- `CP-GAMMA|GBP`: `RECEIVE` 1 250 000, `PAY` 1 000 000, neto `RECEIVE` 250 000, 2 obligaciones.
- Rechazo: `OBL-2026-008|AMOUNT_MUST_BE_POSITIVE`.

La ejecución termina con código `4`.

## Consideraciones y límites

Solo se admite una dirección `RECEIVE` o `PAY` por obligación, no hay fechas de valor, liquidación, intereses, neteo multilateral con contrapartes centrales ni compensación entre divisas. Las posiciones no se ordenan alfabéticamente: conservan el orden de primera aparición. No hay persistencia, auditoría, control de concurrencia ni integración con sistemas de pagos. Antes de un uso real habría que ampliar el modelo de datos, parametrizar límites y divisas, añadir trazabilidad y validar contra los sistemas de la entidad. Este proyecto es una demostración educativa y no se ha probado en IBM z/OS ni en un entorno bancario de producción.
