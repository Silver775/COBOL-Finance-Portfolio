# TAXWITH — funcionamiento

## Objetivo y alcance

TAXWITH es un prototipo batch que calcula retenciones fiscales sobre un lote de pagos de rentas ficticias (`DIVIDEND`, `INTEREST` y `ROYALTY`). Usa una tabla de tasas estatutarias por tipo de renta y residencia (`DOMESTIC` o `NON_RESIDENT`), permite aplicar una tasa de tratado opcional en pagos a no residentes y publica un fichero de postings de retención y otro de pagos rechazados. No presenta declaraciones, no ingresa impuestos en ninguna administración y no se conecta con ningún sistema fiscal. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Abre `data/withholding_rates.dat` para lectura y carga la tabla de tasas en memoria.
   - Las líneas vacías se ignoran.
   - Cada línea válida tiene exactamente tres campos `INCOME_TYPE|RESIDENCY|RATE_BPS`.
   - `INCOME_TYPE` debe ser `DIVIDEND`, `INTEREST` o `ROYALTY` (sin distinguir mayúsculas y con longitud máxima 10).
   - `RESIDENCY` debe ser `DOMESTIC` o `NON_RESIDENT` (sin distinguir mayúsculas y con longitud máxima 12).
   - `RATE_BPS` debe ser exactamente cinco dígitos numéricos entre `00000` y `10000`.
   - Una línea mal formada, una clave duplicada o superar las 20 entradas detiene la ejecución con código `12`.
   - Cierra `data/withholding_rates.dat`.
2. Abre `data/income_payments.dat` para lectura y `output/withholding_postings.dat` y `output/rejected_payments.dat` para escritura, comprobando `FILE STATUS`.
3. Escribe las cabeceras de ambos ficheros de salida.
4. Lee cada línea de pagos y comprueba que no está vacía y que contiene exactamente seis campos delimitados por `|`.
5. Valida los campos en el orden descrito más abajo. El primer motivo aplicable es el que se informa.
6. Si el pago es válido, calcula la tasa efectiva, la retención y el neto, acumula los totales, registra el identificador como visto y escribe el posting.
7. Si el pago es rechazado, escribe `PAYMENT_ID|REASON` en `rejected_payments.dat`.
8. Cierra los ficheros, comprueba el estado de cierre y muestra un resumen con contadores y totales.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

## Formatos de entrada

### Tabla de tasas estatutarias

`data/withholding_rates.dat` es texto delimitado por `|` sin cabecera y con exactamente tres campos por línea:

```text
INCOME_TYPE|RESIDENCY|RATE_BPS
```

En los datos de ejemplo:

| `INCOME_TYPE` | `DOMESTIC` | `NON_RESIDENT` |
|---|---:|---:|
| `DIVIDEND` | `01500` (15,00 %) | `02500` (25,00 %) |
| `INTEREST` | `02000` (20,00 %) | `03000` (30,00 %) |
| `ROYALTY` | `02000` (20,00 %) | `03000` (30,00 %) |

La tasa se expresa en puntos básicos: `01500` equivale a 15,00 % anual. No se admiten dos entradas con la misma pareja `(INCOME_TYPE, RESIDENCY)`.

### Pagos

`data/income_payments.dat` es texto delimitado por `|` sin cabecera y con exactamente seis campos por línea:

```text
PAYMENT_ID|PAYEE_ID|INCOME_TYPE|GROSS_CENTS|RESIDENCY|TREATY_RATE_BPS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `PAYMENT_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre pagos aceptados |
| `PAYEE_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `INCOME_TYPE` | `DIVIDEND`, `INTEREST` o `ROYALTY` | Sin distinguir mayúsculas; longitud máxima 10; se normaliza a mayúsculas |
| `GROSS_CENTS` | Exactamente 12 dígitos | Mayor que cero; importe bruto en céntimos |
| `RESIDENCY` | `DOMESTIC` o `NON_RESIDENT` | Sin distinguir mayúsculas; longitud máxima 12; se normaliza a mayúsculas |
| `TREATY_RATE_BPS` | Exactamente 5 dígitos | Entre `00000` y `10000`; `00000` significa sin tasa de tratado |

Los registros de entrada se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `PAYMENT_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

## Cálculo de la retención

- Para `DOMESTIC`, `TREATY_RATE_BPS` debe ser `00000`; la tasa efectiva es la tasa estatutaria de la tabla para `(INCOME_TYPE, DOMESTIC)`.
- Para `NON_RESIDENT`:
  - Si `TREATY_RATE_BPS` es `00000`, la tasa efectiva es la estatutaria para `(INCOME_TYPE, NON_RESIDENT)`.
  - Si `TREATY_RATE_BPS` es mayor que cero y no supera la estatutaria, la tasa efectiva es la del tratado.
  - Si `TREATY_RATE_BPS` supera la estatutaria, el pago se rechaza con `TREATY_RATE_EXCEEDS_STATUTORY`.
- Si no existe una entrada para la pareja `(INCOME_TYPE, RESIDENCY)`, el pago se rechaza con `NO_RATE_CONFIGURED`.

La retención se calcula con aritmética entera exacta y redondeo half-up (mitades hacia arriba):

```text
tax_cents = (gross_cents × effective_rate_bps + 5000) / 10000
net_cents = gross_cents − tax_cents
```

La división es entera. Al trabajar con valores no negativos, sumar `5000` antes de dividir entre `10000` implementa el redondeo half-up sin coma flotante. Ejemplo: con bruto `000000000030` y tasa `01500`, `(30 × 1500 + 5000) / 10000 = 5` céntimos.

## Formato de salida

`output/withholding_postings.dat` incluye cabecera y una línea por pago válido:

```text
PAYMENT_ID|PAYEE_ID|INCOME_TYPE|GROSS_CENTS|RESIDENCY|RATE_BPS|TAX_CENTS|NET_CENTS
```

`GROSS_CENTS` (12 dígitos), `RATE_BPS` (5 dígitos), `TAX_CENTS` (14 dígitos) y `NET_CENTS` (14 dígitos) se escriben con ceros a la izquierda. `RATE_BPS` es la tasa efectiva aplicada. `INCOME_TYPE` y `RESIDENCY` se emiten en mayúsculas. `output/rejected_payments.dat` contiene `PAYMENT_ID|REASON`.

El resumen por consola muestra el número de tasas cargadas, pagos válidos y rechazados, y los totales de bruto, retención y neto en céntimos.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_6_FIELDS`: número de separadores distinto de 5 o más de seis campos.
3. `PAYMENT_ID_REQUIRED`, `PAYMENT_ID_TOO_LONG`, `PAYMENT_ID_CONTAINS_SPACES`.
4. `PAYEE_ID_REQUIRED`, `PAYEE_ID_TOO_LONG`, `PAYEE_ID_CONTAINS_SPACES`.
5. `INVALID_INCOME_TYPE`.
6. `GROSS_MUST_BE_12_DIGITS`, `GROSS_MUST_BE_POSITIVE`.
7. `INVALID_RESIDENCY`.
8. `TREATY_RATE_MUST_BE_5_DIGITS`, `TREATY_RATE_OUT_OF_RANGE` (mayor que `10000`).
9. `TREATY_NOT_APPLICABLE`: pago `DOMESTIC` con tasa de tratado distinta de `00000`.
10. `NO_RATE_CONFIGURED`: no hay tasa estatutaria para la pareja tipo de renta/residencia.
11. `TREATY_RATE_EXCEEDS_STATUTORY`: tasa de tratado de no residente superior a la estatutaria.
12. `DUPLICATE_PAYMENT_ID`: identificador ya aceptado en una fila anterior.
13. `CAPACITY_EXCEEDED`: límite de 500 pagos aceptados en la tabla de identificadores.

## Límites de tabla y códigos de retorno

- Tabla de tasas estatutarias: máximo 20 entradas sin claves duplicadas. Un exceso o una línea inválida durante la carga es un error fatal (`12`).
- Tabla de pagos aceptados para detección de duplicados: máximo 500. Al superarlo, la fila afectada se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`).

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin pagos rechazados ni desbordamiento de tabla |
| `4` | Lote procesado con uno o más pagos rechazados |
| `8` | Se alcanzó el límite de pagos aceptados (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o tabla de tasas inválida |

## Correspondencia con los datos de ejemplo

Con las cinco líneas de ejemplo (cuatro pagos válidos y uno rechazado):

- `PAY-2026-001`: dividendo doméstico, bruto `10000000`, tasa estatutaria `01500`, retención `1500000`, neto `8500000`.
- `PAY-2026-002`: interés de no residente con tratado `01500` (inferior a la estatutaria `03000`), bruto `5000000`, retención `750000`, neto `4250000`.
- `PAY-2026-003`: royalty de no residente sin tratado, tasa estatutaria `03000`, bruto `2000000`, retención `600000`, neto `1400000`.
- `PAY-2026-004`: dividendo doméstico de `30` céntimos, retención half-up `5`, neto `25`.
- Rechazo: `PAY-2026-005|TREATY_RATE_EXCEEDS_STATUTORY` (tratado `03500` frente a estatutaria `03000`).

Totales: bruto `17000030`, retención `2850005`, neto `14150025` céntimos. La ejecución termina con código `4`.

## Consideraciones y límites

Solo se admiten tres tipos de renta, dos residencias y una tasa por pareja. No hay convenios fiscales por país, tipos reducidos por tramo, exenciones, mínimos exentos, retenciones acumuladas por beneficiario, declaraciones, ingresos, redondeo distinto del half-up ni integración con sistemas fiscales. La tabla de tasas se recarga en cada ejecución y no hay persistencia, auditoría ni control de concurrencia. Este proyecto es una demostración educativa y no se ha probado en IBM z/OS ni en un entorno fiscal de producción.
