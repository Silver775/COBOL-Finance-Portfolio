# CASHFLOW — funcionamiento

## Objetivo y alcance

CASHFLOW es un prototipo batch que proyecta saldos ficticios por cuenta a partir de un saldo inicial y un lote de movimientos de caja. Aplica cada movimiento válido en el orden del fichero, publica el saldo resultante con estado `OK` u `OVERDRAFT` y registra los movimientos rechazados con su motivo. No ejecuta pagos, no mueve dinero real ni se conecta con sistemas de tesorería. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Lee la primera línea de `data/process_date.dat` y valida que sea una fecha `YYYYMMDD` real. Si el fichero falta, está vacío (sin líneas), la línea no tiene 8 caracteres o la fecha no existe, se detiene la ejecución con código de retorno `12`. Las líneas adicionales se ignoran.
2. Abre y carga `data/opening_balances.dat` en una tabla de hasta 100 cuentas, comprobando que cada línea tiene tres campos válidos, que la divisa tiene tres letras y que el identificador no está repetido. Las líneas vacías se ignoran. Un error de formato, una cuenta duplicada o más de 100 cuentas detienen la ejecución con código `12`.
3. Abre `data/cash_items.dat` para lectura y `output/cashflow_projection.dat` y `output/rejected_items.dat` para escritura, comprobando `FILE STATUS`.
4. Escribe las cabeceras de ambos ficheros de salida.
5. Lee cada línea de movimientos y comprueba que no está vacía y que contiene exactamente seis campos delimitados por `|`.
6. Valida los campos en el orden descrito más abajo. El primer motivo aplicable es el que se informa.
7. Si el movimiento es válido, comprueba que la cuenta existe, que la divisa coincide, que el identificador no está duplicado y que queda capacidad en la tabla de movimientos aceptados.
8. Aplica el importe al saldo de la cuenta: suma para `IN` y resta para `OUT`. Determina el estado del saldo y escribe la línea en `cashflow_projection.dat`.
9. Si el movimiento es rechazado, no modifica ningún saldo y escribe `ITEM_ID|REASON` en `rejected_items.dat`.
10. Al terminar la lectura, cierra los ficheros, comprueba el estado de cierre y muestra un resumen con contadores, totales y cuentas en descubierto.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

## Formatos de entrada

### Fecha de proceso

`data/process_date.dat` contiene en su primera línea una fecha `YYYYMMDD` (las líneas adicionales se ignoran). Los espacios finales se recortan y el valor debe tener exactamente 8 caracteres. El año mínimo aceptado es 1601 y los años bisiestos siguen la regla gregoriana.

### Saldos iniciales

`data/opening_balances.dat` es texto delimitado por `|` sin cabecera y con exactamente tres campos por línea:

```text
ACCOUNT_ID|CURRENCY|OPENING_BALANCE_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `ACCOUNT_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único |
| `CURRENCY` | Exactamente 3 letras | Recortada y convertida a mayúsculas |
| `OPENING_BALANCE_CENTS` | Exactamente 12 dígitos | Saldo inicial en céntimos; cero permitido |

### Movimientos de caja

`data/cash_items.dat` es texto delimitado por `|` sin cabecera y con exactamente seis campos por línea:

```text
ITEM_ID|ACCOUNT_ID|CURRENCY|VALUE_DATE|DIRECTION|AMOUNT_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `ITEM_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre movimientos aceptados |
| `ACCOUNT_ID` | 1 a 16 | Obligatorio, sin espacios interiores; debe existir en `opening_balances.dat` |
| `CURRENCY` | Exactamente 3 letras | Recortada y convertida a mayúsculas; debe coincidir con la de la cuenta |
| `VALUE_DATE` | Exactamente 8 dígitos `YYYYMMDD` | Fecha real; año mínimo 1601; no anterior a la fecha de proceso |
| `DIRECTION` | `IN` u `OUT` | Recortada, sin espacios interiores y convertida a mayúsculas |
| `AMOUNT_CENTS` | Exactamente 12 dígitos | Mayor que cero; importe en céntimos |

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `ITEM_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

## Acumulación de saldos y formato de salida

Los movimientos se aplican en el orden en que aparecen en `data/cash_items.dat`; el programa no los reordena por `VALUE_DATE`. Para cada movimiento aceptado:

```text
if DIRECTION = IN:  balance = balance + AMOUNT_CENTS
if DIRECTION = OUT: balance = balance − AMOUNT_CENTS
if balance < 0:  BALANCE_STATUS = OVERDRAFT; BALANCE_AFTER_CENTS = valor absoluto
else:            BALANCE_STATUS = OK;        BALANCE_AFTER_CENTS = balance
```

`output/cashflow_projection.dat` incluye cabecera y una línea por movimiento aceptado:

```text
ITEM_ID|ACCOUNT_ID|CURRENCY|VALUE_DATE|DIRECTION|AMOUNT_CENTS|BALANCE_AFTER_CENTS|BALANCE_STATUS
```

`AMOUNT_CENTS` se escribe con 12 dígitos y `BALANCE_AFTER_CENTS` con 15 dígitos. Cuando el saldo es negativo, la columna de saldo muestra su valor absoluto y el estado `OVERDRAFT`. `output/rejected_items.dat` contiene `ITEM_ID|REASON`.

El resumen por consola muestra la fecha de proceso, cuentas cargadas, movimientos válidos y rechazados, entradas totales, salidas totales y cuentas en descubierto. Una cuenta se contabiliza como en descubierto si su saldo fue negativo en algún movimiento válido, aunque un movimiento posterior lo reponga.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_6_FIELDS`: número de separadores distinto de 5 o más de seis campos.
3. `ITEM_ID_REQUIRED`, `ITEM_ID_TOO_LONG`, `ITEM_ID_CONTAINS_SPACES`.
4. `ACCOUNT_ID_REQUIRED`, `ACCOUNT_ID_TOO_LONG`, `ACCOUNT_ID_CONTAINS_SPACES`.
5. `INVALID_CURRENCY`.
6. `INVALID_VALUE_DATE`.
7. `VALUE_DATE_BEFORE_PROCESS`.
8. `INVALID_DIRECTION`.
9. `AMOUNT_MUST_BE_12_DIGITS`, `AMOUNT_MUST_BE_POSITIVE`.
10. `ACCOUNT_NOT_FOUND`.
11. `CURRENCY_MISMATCH`.
12. `DUPLICATE_ITEM_ID`: identificador ya aceptado en una fila anterior.
13. `CAPACITY_EXCEEDED`: límite de 500 movimientos aceptados en la tabla de duplicados.

## Límites de tablas y códigos de retorno

- Tabla de cuentas iniciales: máximo 100. Una línea inválida, una cuenta duplicada o más de 100 cuentas detienen la ejecución con código `12`.
- Tabla de movimientos aceptados para detección de duplicados: máximo 500. Si está llena y llega un movimiento nuevo, la fila se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`). La comprobación de duplicado se hace antes que la de capacidad.

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con uno o más movimientos rechazados |
| `8` | Se alcanzó el límite de 500 movimientos aceptados (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, fecha de proceso ausente, vacía o inválida, o error en los saldos iniciales |

## Correspondencia con los datos de ejemplo

Fecha de proceso: `20261231`.

| Cuenta | Divisa | Saldo inicial |
|---|---|---:|
| `ACC-001` | `EUR` | 1000000 |
| `ACC-002` | `USD` | 500000 |
| `ACC-003` | `EUR` | 100000 |

Movimientos aceptados:

| Movimiento | Cuenta | Fecha valor | Dirección | Importe | Saldo real tras movimiento | Salida `BALANCE_AFTER_CENTS` | Estado |
|---|---|---|---:|---:|---:|---:|---|
| `CF-001` | `ACC-001` | 20270105 | `IN` | 250000 | 1250000 | 1250000 | `OK` |
| `CF-002` | `ACC-001` | 20270110 | `OUT` | 500000 | 750000 | 750000 | `OK` |
| `CF-003` | `ACC-001` | 20270115 | `OUT` | 1000000 | −250000 | 250000 | `OVERDRAFT` |
| `CF-004` | `ACC-002` | 20270120 | `IN` | 100000 | 600000 | 600000 | `OK` |
| `CF-005` | `ACC-002` | 20270125 | `OUT` | 700000 | −100000 | 100000 | `OVERDRAFT` |
| `CF-006` | `ACC-003` | 20270101 | `IN` | 1 | 100001 | 100001 | `OK` |
| `CF-009` | `ACC-003` | 20261231 | `OUT` | 50 | 99951 | 99951 | `OK` |

- `CF-009` tiene fecha valor igual a la fecha de proceso y se acepta.
- Rechazos: `CF-007|ACCOUNT_NOT_FOUND`, `CF-008|CURRENCY_MISMATCH`, `CF-010|VALUE_DATE_BEFORE_PROCESS`, `CF-011|INVALID_VALUE_DATE`, `CF-012|INVALID_DIRECTION`, `CF-013|AMOUNT_MUST_BE_POSITIVE` y `CF-001|DUPLICATE_ITEM_ID`.

Movimientos válidos: `7`; rechazados: `7`. Entradas totales: `350001` céntimos; salidas totales: `2200050` céntimos; cuentas en descubierto: `2`. La ejecución termina con código `4`.

## Consideraciones y límites

Solo se maneja una medida monetaria en céntimos por cuenta; la divisa es una etiqueta de control de tres letras y no se convierte entre divisas. No hay ordenación por fecha valor, procesamiento de cámaras de compensación, saldos mínimos, límites de crédito, intereses ni conciliación bancaria. El saldo es una proyección acumulada en memoria; no se generan asientos contables, no hay persistencia, auditoría ni control de concurrencia. Las tablas tienen límites fijos (100 cuentas y 500 movimientos aceptados). Este proyecto es una demostración educativa y no se ha probado en IBM z/OS ni en un entorno bancario de producción.
