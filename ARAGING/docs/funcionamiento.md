# ARAGING — funcionamiento

## Objetivo y alcance

ARAGING es un prototipo batch que clasifica facturas pendientes ficticias en tramos de antigüedad de saldo respecto a una fecha de proceso y agrega los importes por cliente. Genera un informe de aging por cliente y un fichero de facturas rechazadas con su motivo. No contabiliza cobros, no modifica facturas ni se conecta con ningún sistema de gestión. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Lee la primera línea de `data/process_date.dat` y valida que sea una fecha `YYYYMMDD` real. Si el fichero falta, está vacío (sin líneas), la línea no tiene 8 caracteres o la fecha no existe, se detiene la ejecución con código de retorno `12`. Las líneas adicionales se ignoran.
2. Abre `data/open_invoices.dat` para lectura y `output/aging_by_customer.dat` y `output/rejected_invoices.dat` para escritura, comprobando `FILE STATUS`.
3. Escribe las cabeceras de ambos ficheros de salida.
4. Lee cada línea de facturas y comprueba que no está vacía y que contiene exactamente cuatro campos delimitados por `|`.
5. Valida los campos en el orden descrito más abajo. El primer motivo aplicable es el que se informa.
6. Si la factura es válida, calcula los días vencidos respecto a la fecha de proceso, localiza o crea el cliente en la tabla (máximo 100 clientes), acumula el importe en el tramo correspondiente y en el total del cliente, registra el identificador de factura como visto y actualiza los totales globales.
7. Si la factura es rechazada, escribe `INVOICE_ID|REASON` en `rejected_invoices.dat`.
8. Al terminar la lectura, recorre los clientes en orden de primera aparición y escribe una línea por cliente con los cinco tramos, el total y el número de facturas.
9. Cierra los ficheros, comprueba el estado de cierre y muestra un resumen con contadores y saldo total pendiente.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

## Formatos de entrada

### Fecha de proceso

`data/process_date.dat` contiene en su primera línea una fecha `YYYYMMDD` (las líneas adicionales se ignoran). Los espacios finales se recortan y el valor debe tener exactamente 8 caracteres. El año mínimo aceptado es 1601 y los años bisiestos siguen la regla gregoriana.

### Facturas pendientes

`data/open_invoices.dat` es texto delimitado por `|` sin cabecera y con exactamente cuatro campos por línea:

```text
INVOICE_ID|CUSTOMER_ID|DUE_DATE|OUTSTANDING_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `INVOICE_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre facturas aceptadas |
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `DUE_DATE` | Exactamente 8 dígitos `YYYYMMDD` | Fecha real; año mínimo 1601; los años bisiestos siguen la regla gregoriana |
| `OUTSTANDING_CENTS` | Exactamente 12 dígitos | Mayor que cero; saldo pendiente en céntimos |

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `INVOICE_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

## Clasificación por antigüedad y agregación

Los días vencidos se calculan como la diferencia en días naturales entre la fecha de proceso y `DUE_DATE`:

```text
days_past_due = INTEGER-OF-DATE(process_date) − INTEGER-OF-DATE(due_date)
```

Un `DUE_DATE` posterior a la fecha de proceso produce un valor negativo y se clasifica como `CURRENT` (no vencido). Los tramos son:

| Condición (`days_past_due`) | Tramo | Columna de salida |
|---|---|---|
| `<= 0` | No vencido o vence hoy | `CURRENT_CENTS` |
| `1` a `30` | Vencido de 1 a 30 días | `DAYS_1_30_CENTS` |
| `31` a `60` | Vencido de 31 a 60 días | `DAYS_31_60_CENTS` |
| `61` a `90` | Vencido de 61 a 90 días | `DAYS_61_90_CENTS` |
| `91` o más | Vencido más de 90 días | `DAYS_OVER_90_CENTS` |

Cada factura válida suma su `OUTSTANDING_CENTS` completo al tramo que le corresponde y al total del cliente. Los clientes se emiten en el orden en que aparecen por primera vez en el fichero de entrada. No hay compensación de importes negativos ni divisas.

## Formato de salida

`output/aging_by_customer.dat` incluye cabecera y una línea por cliente con al menos una factura aceptada:

```text
CUSTOMER_ID|CURRENT_CENTS|DAYS_1_30_CENTS|DAYS_31_60_CENTS|DAYS_61_90_CENTS|DAYS_OVER_90_CENTS|TOTAL_CENTS|INVOICE_COUNT
```

Los seis importes (`CURRENT_CENTS`, los cuatro tramos y `TOTAL_CENTS`) se escriben con 15 dígitos y ceros a la izquierda. `INVOICE_COUNT` se escribe sin ceros a la izquierda. `TOTAL_CENTS` es la suma de los cinco tramos del cliente. `output/rejected_invoices.dat` contiene `INVOICE_ID|REASON`.

El resumen por consola muestra la fecha de proceso, número de facturas válidas y rechazadas, número de clientes con saldo y saldo total pendiente en céntimos.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_4_FIELDS`: número de separadores distinto de 3 o más de cuatro campos.
3. `INVOICE_ID_REQUIRED`, `INVOICE_ID_TOO_LONG`, `INVOICE_ID_CONTAINS_SPACES`.
4. `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`.
5. `INVALID_DUE_DATE`.
6. `OUTSTANDING_MUST_BE_12_DIGITS`, `OUTSTANDING_MUST_BE_POSITIVE`.
7. `DUPLICATE_INVOICE_ID`: identificador ya aceptado en una fila anterior.
8. `CAPACITY_EXCEEDED`: límite de 500 facturas aceptadas en la tabla de identificadores o de 100 clientes distintos en la tabla de aging.

## Límites de tablas y códigos de retorno

- Tabla de facturas aceptadas para detección de duplicados: máximo 500.
- Tabla de clientes para agregación de tramos: máximo 100.
- Si la tabla de facturas está llena, la fila afectada se rechaza con `CAPACITY_EXCEEDED`. Si la tabla de clientes está llena y llega una factura de un cliente nuevo, esa fila también se rechaza con `CAPACITY_EXCEEDED`. En ambos casos la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`). Las facturas posteriores de clientes ya existentes pueden seguir aceptándose mientras quede capacidad en la tabla de facturas.

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con una o más facturas rechazadas |
| `8` | Se alcanzó un límite de tabla (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o fecha de proceso ausente, vacía o inválida |

## Correspondencia con los datos de ejemplo

Fecha de proceso: `20261231`.

- `INV-2026-001|CUST-ALPHA|20270115|1200000`: vence después del proceso (`-15` días) → `CURRENT`.
- `INV-2026-002|CUST-ALPHA|20261201|500000`: `30` días → `DAYS_1_30`.
- `INV-2026-003|CUST-BETA|20261115|750000`: `46` días → `DAYS_31_60`.
- `INV-2026-004|CUST-BETA|20261001|250000`: `91` días → `DAYS_OVER_90`.
- `INV-2026-005|CUST-GAMMA|20260801|100000`: `152` días → `DAYS_OVER_90`.
- `INV-2026-006|CUST-ALPHA|20261231|1`: `0` días → `CURRENT`.
- Rechazo: `INV-2026-007|INVALID_DUE_DATE` (`20260230` no existe).

Resultado por cliente:

| Cliente | `CURRENT` | `1-30` | `31-60` | `61-90` | `>90` | `TOTAL` | Facturas |
|---|---:|---:|---:|---:|---:|---:|---:|
| `CUST-ALPHA` | 1200001 | 500000 | 0 | 0 | 0 | 1700001 | 3 |
| `CUST-BETA` | 0 | 0 | 750000 | 0 | 250000 | 1000000 | 2 |
| `CUST-GAMMA` | 0 | 0 | 0 | 0 | 100000 | 100000 | 1 |

Saldo total pendiente: `2800001` céntimos. Facturas válidas: `6`; rechazadas: `1`. La ejecución termina con código `4`.

## Consideraciones y límites

Solo se manejan facturas con fecha de vencimiento y saldo positivo en una única medida monetaria. No hay fechas de emisión, cobros parciales, intereses de demora, castigos de cartera, divisas, ajustes por tipo de cambio, provisión de incobrables ni integración contable. La clasificación se basa únicamente en días naturales respecto a la fecha de vencimiento y no aplica calendarios de festivos. Las tablas tienen límites fijos (100 clientes y 500 facturas aceptadas) y no hay persistencia, auditoría ni control de concurrencia. Este proyecto es una demostración educativa y no se ha probado en IBM z/OS ni en un entorno bancario de producción.
