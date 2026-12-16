# LIMITMON — funcionamiento

## Objetivo y alcance

LIMITMON es un prototipo batch que monitoriza límites de crédito por cliente y agrega sus exposiciones en distintas divisas convirtiéndolas a céntimos de euro. Carga en memoria tablas de tipos de cambio y de clientes con límite, acumula las exposiciones válidas por cliente, calcula la utilización en puntos básicos y marca cada cliente como `OVER_LIMIT` o `WITHIN_LIMIT`. Los registros inválidos se escriben en un fichero de rechazos con su origen y motivo. No consulta sistemas de riesgo, no actualiza límites ni ejecuta bloqueos. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Abre `data/fx_rates.dat`, `data/customer_limits.dat` y `data/exposures.dat` para lectura y `output/limit_utilization.dat` y `output/rejected_records.dat` para escritura, comprobando `FILE STATUS`.
2. Escribe las cabeceras de los dos ficheros de salida.
3. Carga las divisas y tipos de cambio en orden; cada registro válido se añade a la tabla de divisas y cada rechazo se escribe en el fichero de rechazos.
4. Carga los clientes y sus límites en orden; cada registro válido se añade a la tabla de clientes con exposición inicial cero.
5. Procesa las exposiciones en orden: valida el registro, busca el cliente y la divisa en las tablas, convierte el importe a céntimos de euro y lo suma a la exposición acumulada del cliente.
6. Recorre los clientes cargados en orden de carga, calcula la utilización, determina el estado y escribe una fila en `limit_utilization.dat` por cliente.
7. Cierra los ficheros, comprueba el estado de cierre y muestra un resumen.

Un registro inválido no detiene el lote: se rechaza y se continúa. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida. El orden de los rechazos en el fichero es el de proceso: primero los de `data/fx_rates.dat`, después los de `data/customer_limits.dat` y por último los de `data/exposures.dat`.

## Formatos de entrada

Todos los ficheros son texto delimitado por `|`, sin cabecera, y se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir.

### Tipos de cambio: `data/fx_rates.dat`

Dos campos por línea:

```text
CURRENCY|RATE_MICROS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `CURRENCY` | Exactamente 3 letras | Se normaliza a mayúsculas; no se admiten duplicados |
| `RATE_MICROS` | Exactamente 7 dígitos | Mayor que cero; tipo de cambio en millonésimas de euro por unidad mayor de la divisa |

`RATE_MICROS` expresa cuántas millonésimas de euro vale una unidad mayor de la divisa: `1000000` es paridad (1,000000 EUR por unidad), `0920000` es 0,92 EUR por USD, `1170000` es 1,17 EUR por GBP y `1040000` es 1,04 EUR por CHF. El euro se incluye en la tabla con `1000000`.

El programa supone que todas las divisas de entrada se expresan en unidades menores de dos decimales (céntimos), como EUR, USD, GBP o CHF; en ese caso, y solo en ese caso, la conversión a céntimos de euro es:

```text
eur_cents = (amount_minor × rate_micros + 500000) / 1000000
```

con división entera y redondeo half-up (`+ 500000` es la mitad del denominador). No se modelan divisas de 0 o 3 decimales (JPY, KWD, etc.), spreads de compra/venta ni fechas de vigencia del tipo. Los identificadores de divisa se normalizan a mayúsculas antes de comprobar duplicados y de buscar en la tabla.

### Límites por cliente: `data/customer_limits.dat`

Tres campos por línea:

```text
CUSTOMER_ID|RISK_GRADE|LIMIT_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores; no se admiten duplicados |
| `RISK_GRADE` | `LOW`, `MEDIUM` o `HIGH` | Se normaliza a mayúsculas; es informativo y no modifica el límite |
| `LIMIT_CENTS` | Exactamente 12 dígitos | Mayor que cero; límite en céntimos de euro |

El límite se expresa directamente en céntimos de euro (`LIMIT_EUR_CENTS` en la salida). Los identificadores de cliente se normalizan recortando espacios exteriores y se comparan distinguiendo mayúsculas y minúsculas.

### Exposiciones: `data/exposures.dat`

Cuatro campos por línea:

```text
EXPOSURE_ID|CUSTOMER_ID|CURRENCY|AMOUNT_MINOR
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `EXPOSURE_ID` | 1 a 16 | Obligatorio, sin espacios interiores |
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores; debe existir en la tabla de clientes cargados |
| `CURRENCY` | Exactamente 3 letras | Se normaliza a mayúsculas; debe existir en la tabla de divisas cargadas |
| `AMOUNT_MINOR` | Exactamente 11 dígitos | Mayor que cero; importe en unidades menores (céntimos) de la divisa |

Una exposición cuyo cliente o divisa haya sido rechazado en su carga se rechaza con `UNKNOWN_CUSTOMER` o `UNKNOWN_CURRENCY`. La comprobación de cliente se realiza antes que la de divisa. El importe se convierte con la fórmula anterior y el resultado se suma a la exposición acumulada del cliente; las exposiciones no se guardan individualmente, solo el total por cliente.

## Cálculo de utilización y estado

Para cada cliente cargado, con `exposure_eur_cents` acumulado y `limit_eur_cents`:

```text
utilization_bps = (exposure_eur_cents × 10000 + limit_eur_cents / 2) / limit_eur_cents
```

La división es entera y el resultado son puntos básicos redondeados half-up (10000 bps = 100 % del límite). La utilización se escribe sin ceros a la izquierda (`0`, `5200`, `11520`, etc.). El estado es `OVER_LIMIT` si la exposición supera estrictamente el límite y `WITHIN_LIMIT` en caso contrario, incluido el caso de utilización exactamente igual a 10000 bps. El grado de riesgo no altera el cálculo.

Capacidad y protección de desbordamiento:

- La tabla de divisas admite como máximo 50 entradas y la de clientes 200. Si se intenta cargar una entrada válida adicional con la tabla llena, se rechaza con `CAPACITY_EXCEEDED`, no se almacena y se activa el código de retorno `8`. Las entradas ya cargadas siguen procesándose.
- Si la exposición acumulada de un cliente superara `80000000000000` céntimos (8 × 10¹³ EUR en céntimos), el programa la satura en ese valor y activa el código de retorno `8` para evitar desbordar la aritmética entera de 18 dígitos de la utilización. Es una salvaguarda técnica; no genera un registro de rechazo.

## Ficheros de salida

`output/limit_utilization.dat` contiene cabecera y una fila por cliente cargado, en el orden en que se cargaron los límites:

```text
CUSTOMER_ID|RISK_GRADE|LIMIT_EUR_CENTS|EXPOSURE_EUR_CENTS|UTILIZATION_BPS|STATUS
```

`LIMIT_EUR_CENTS` tiene 12 dígitos, `EXPOSURE_EUR_CENTS` 15 dígitos con ceros a la izquierda y `UTILIZATION_BPS` se escribe sin ceros a la izquierda. `RISK_GRADE` se emite en mayúsculas.

`output/rejected_records.dat` contiene cabecera y una fila por registro rechazado:

```text
SOURCE|KEY|REASON
```

`SOURCE` es `RATE`, `LIMIT` o `EXPOSURE`. `KEY` es el primer campo del registro (divisa, identificador de cliente o identificador de exposición) recortado y limitado a 16 caracteres en la salida de rechazos, para conservar la trazabilidad sin romper las columnas. En los rechazos de exposiciones por cliente, `KEY` sigue siendo el identificador de la exposición.

## Motivos de rechazo

Orden de validación y motivos por origen; se informa el primer motivo aplicable:

- `RATE` (`data/fx_rates.dat`): `EMPTY_RECORD`; `EXPECTED_2_FIELDS`; `INVALID_CURRENCY` (longitud distinta de 3 o caracteres no alfabéticos); `RATE_MUST_BE_7_DIGITS`; `RATE_MUST_BE_POSITIVE` (valor cero); `DUPLICATE_CURRENCY`; `CAPACITY_EXCEEDED`.
- `LIMIT` (`data/customer_limits.dat`): `EMPTY_RECORD`; `EXPECTED_3_FIELDS`; `CUSTOMER_ID_REQUIRED`; `CUSTOMER_ID_TOO_LONG` (más de 12); `CUSTOMER_ID_CONTAINS_SPACES`; `INVALID_RISK_GRADE`; `LIMIT_MUST_BE_12_DIGITS`; `LIMIT_MUST_BE_POSITIVE`; `DUPLICATE_CUSTOMER_ID`; `CAPACITY_EXCEEDED`.
- `EXPOSURE` (`data/exposures.dat`): `EMPTY_RECORD`; `EXPECTED_4_FIELDS`; `EXPOSURE_ID_REQUIRED`; `EXPOSURE_ID_TOO_LONG` (más de 16); `EXPOSURE_ID_CONTAINS_SPACES`; `CUSTOMER_ID_REQUIRED`; `CUSTOMER_ID_TOO_LONG`; `CUSTOMER_ID_CONTAINS_SPACES`; `INVALID_CURRENCY`; `AMOUNT_MUST_BE_11_DIGITS`; `AMOUNT_MUST_BE_POSITIVE`; `UNKNOWN_CUSTOMER`; `UNKNOWN_CURRENCY`.

## Códigos de retorno

Precedencia de mayor a menor:

| Código | Significado |
|---:|---|
| `12` | Error de apertura, lectura, escritura o cierre de ficheros |
| `8` | Desbordamiento de capacidad de las tablas (divisas o clientes) o saturación de la exposición acumulada |
| `4` | Lote procesado con uno o más registros rechazados o con algún cliente `OVER_LIMIT` |
| `0` | Lote procesado sin rechazos, sin excesos y sin desbordamientos |

Si concurren un rechazo y un exceso de límite sin problemas de capacidad, el código es `4`. Un desbordamiento de capacidad prevalece sobre `4`, y un error fatal de fichero prevalece sobre todos.

## Correspondencia con los datos de ejemplo

Con los datos incluidos se cargan 4 divisas (EUR, USD, GBP y CHF; `JPY|0000000` se rechaza por `RATE_MUST_BE_POSITIVE`) y 4 clientes (`BAD-CUST` se rechaza por `LIMIT_MUST_BE_POSITIVE`). Se procesan 6 exposiciones válidas y 3 rechazadas (`EXP-2026-007` por divisa desconocida, `EXP-2026-008` por cliente desconocido y `EXP-2026-009` por importe de 12 dígitos). `CUST-001` queda en `OVER_LIMIT` con 11520 bps y el resto en `WITHIN_LIMIT`; `CUST-002` acumula 3270000 céntimos (6540 bps) y `CUST-003` 1040000 céntimos (5200 bps). Hay 5 rechazos y el código de retorno es `4`.

## Consideraciones y límites

El prototipo mantiene todo el estado en memoria: no hay persistencia, auditoría, histórico de exposiciones ni control de concurrencia. La conversión asume divisas de dos decimales y un único tipo de cambio por divisa sin fecha de vigencia; no modela spreads, redondeos por operación individual (solo redondea cada conversión de exposición antes de agregar) ni posiciones netas o compensación entre exposiciones. El grado de riesgo es meramente informativo. Los límites son por cliente y en euros; no hay límites por producto, sector o grupo. El truncamiento de claves de rechazo a 16 caracteres es una decisión de formato.

Antes de un uso real habría que ampliar el modelo de datos, parametrizar tablas y límites (o leerlos de un sistema de referencia), añadir trazabilidad, tratamiento centralizado de errores y pruebas de integración con los sistemas de la entidad. Este proyecto es una demostración educativa y no se ha validado en IBM z/OS ni en un entorno bancario de producción.
