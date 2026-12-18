# ARAGING

**[Read this documentation in English](README.en.md)**

**Antigüedad de saldos pendientes por cliente y tramos de vencimiento**

ARAGING clasifica facturas pendientes ficticias en tramos de antigüedad respecto a una fecha de proceso y agrega los importes por cliente. Calcula los días vencidos con fechas naturales reales, separa las facturas válidas de las rechazadas con motivos estables y publica un informe por cliente y un fichero de rechazos.

> Proyecto educativo de portfolio. No contabiliza cobros, no modifica facturas y no se ha validado para banca de producción ni en IBM z/OS.

## Funcionalidad

- Lee la fecha de proceso (`YYYYMMDD`) de `data/process_date.dat`; si el fichero falta, está vacío o la fecha es inválida, la ejecución termina con código `12`.
- Exige exactamente cuatro campos delimitados por `|` por cada factura.
- Valida `INVOICE_ID` (1 a 16 caracteres, sin espacios), `CUSTOMER_ID` (1 a 12 caracteres, sin espacios), una fecha de vencimiento real (`YYYYMMDD`, año mínimo 1601) y un saldo de 12 dígitos en céntimos mayor que cero.
- Calcula los días vencidos como la diferencia en días naturales entre la fecha de proceso y la fecha de vencimiento.
- Clasifica cada factura en `CURRENT` (vencimiento hoy o futuro), `1-30`, `31-60`, `61-90` o `OVER_90` (91 días o más).
- Agrega por cliente los cinco tramos, el total y el número de facturas, en orden de primera aparición.
- Detecta identificadores de factura duplicados entre las facturas aceptadas.
- Comprueba el estado de fichero en apertura, lectura, escritura y cierre.
- Devuelve códigos de retorno diferenciados: `0`, `4`, `8` y `12`.

## Requisitos y ejecución

Requiere GNU/Linux (o un entorno Bash con GnuCOBOL), Bash y [GnuCOBOL](https://gnucobol.sourceforge.io/) (`cobc`). Desde este directorio:

```bash
./build.sh
./run.sh
```

También están disponibles:

```bash
make build
make run
make test
make clean
```

`make test` compila el programa y ejecuta las pruebas de integración. Las pruebas utilizan un directorio temporal y no modifican los datos de ejemplo del repositorio.

Con los datos de ejemplo incluidos (6 facturas válidas y 1 rechazada), `./run.sh` termina con código de retorno `4`, 3 clientes con saldo y un saldo pendiente total de 2 800 001 céntimos.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno bancario de producción.

## Formato de entrada

### Fecha de proceso

`data/process_date.dat` contiene en su primera línea una fecha `YYYYMMDD` (las líneas adicionales se ignoran). Los espacios finales se recortan y el valor debe tener exactamente 8 caracteres. El año mínimo aceptado es 1601 y los años bisiestos siguen la regla gregoriana.

### Facturas

`data/open_invoices.dat` es texto delimitado por `|` sin cabecera y con exactamente cuatro campos por línea:

```text
INVOICE_ID|CUSTOMER_ID|DUE_DATE|OUTSTANDING_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `INVOICE_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre facturas aceptadas |
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `DUE_DATE` | Exactamente 8 dígitos `YYYYMMDD` | Fecha real; año mínimo 1601; años bisiestos gregorianos |
| `OUTSTANDING_CENTS` | Exactamente 12 dígitos | Mayor que cero; saldo pendiente en céntimos |

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `INVOICE_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

## Clasificación y formato de salida

```text
days_past_due = INTEGER-OF-DATE(process_date) − INTEGER-OF-DATE(due_date)
```

| Condición (`days_past_due`) | Tramo | Columna de salida |
|---|---|---|
| `<= 0` | No vencido o vence hoy | `CURRENT_CENTS` |
| `1` a `30` | Vencido de 1 a 30 días | `DAYS_1_30_CENTS` |
| `31` a `60` | Vencido de 31 a 60 días | `DAYS_31_60_CENTS` |
| `61` a `90` | Vencido de 61 a 90 días | `DAYS_61_90_CENTS` |
| `91` o más | Vencido más de 90 días | `DAYS_OVER_90_CENTS` |

Cada factura válida suma su importe completo al tramo correspondiente y al total del cliente. Los clientes se emiten en el orden de primera aparición en el fichero de entrada.

`output/aging_by_customer.dat` incluye cabecera y una línea por cliente:

```text
CUSTOMER_ID|CURRENT_CENTS|DAYS_1_30_CENTS|DAYS_31_60_CENTS|DAYS_61_90_CENTS|DAYS_OVER_90_CENTS|TOTAL_CENTS|INVOICE_COUNT
```

Los seis importes se escriben con 15 dígitos y ceros a la izquierda. `INVOICE_COUNT` se escribe sin ceros a la izquierda. `output/rejected_invoices.dat` contiene `INVOICE_ID|REASON`.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_4_FIELDS`: número de separadores distinto de 3 o más de cuatro campos.
3. `INVOICE_ID_REQUIRED`, `INVOICE_ID_TOO_LONG`, `INVOICE_ID_CONTAINS_SPACES`.
4. `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`.
5. `INVALID_DUE_DATE`.
6. `OUTSTANDING_MUST_BE_12_DIGITS`, `OUTSTANDING_MUST_BE_POSITIVE`.
7. `DUPLICATE_INVOICE_ID`: identificador ya aceptado en una fila anterior.
8. `CAPACITY_EXCEEDED`: límite de 500 facturas aceptadas o de 100 clientes distintos.

## Límites de tablas y códigos de retorno

- Tabla de facturas aceptadas para detección de duplicados: máximo 500.
- Tabla de clientes para agregación: máximo 100.
- Al superar la tabla de facturas, o la de clientes cuando llega una factura de un cliente nuevo, la fila afectada se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`). Las facturas posteriores de clientes ya existentes pueden seguir aceptándose mientras quede capacidad en la tabla de facturas.

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con una o más facturas rechazadas |
| `8` | Se alcanzó un límite de tabla (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o fecha de proceso ausente, vacía o inválida |

## Resultados con los datos de ejemplo

Fecha de proceso: `20261231`.

| Cliente | `CURRENT` | `1-30` | `31-60` | `61-90` | `>90` | `TOTAL` | Facturas |
|---|---:|---:|---:|---:|---:|---:|---:|
| `CUST-ALPHA` | 1200001 | 500000 | 0 | 0 | 0 | 1700001 | 3 |
| `CUST-BETA` | 0 | 0 | 750000 | 0 | 250000 | 1000000 | 2 |
| `CUST-GAMMA` | 0 | 0 | 0 | 0 | 100000 | 100000 | 1 |

- Válidas: `6`; rechazadas: `1` (`INV-2026-007|INVALID_DUE_DATE`).
- Saldo total pendiente: `2800001` céntimos.
- Código de retorno: `4`.

## Estructura

- `src/ARAGING.cbl`: programa COBOL.
- `data/process_date.dat`, `data/open_invoices.dat`: entradas ficticias de ejemplo.
- `output/`: destino de resultados.
- `tests/test_araging.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/araging-build.yml` instala GnuCOBOL en un runner Ubuntu, compila ARAGING, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`PROCDD`, `INVDD`, `AGINGDD`, `REJDD`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Solo se manejan facturas con fecha de vencimiento y saldo positivo en una única medida monetaria; no hay divisas ni tipo de cambio.
- No hay fechas de emisión, cobros parciales, intereses de demora, castigos de cartera, provisión de incobrables ni integración contable.
- La clasificación usa días naturales respecto a la fecha de vencimiento y no aplica calendarios de festivos.
- Las tablas tienen límites fijos (100 clientes y 500 facturas aceptadas) y no hay persistencia, auditoría ni control de concurrencia.
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- Los datos incluidos son ficticios y no representan clientes, facturas ni saldos reales.

## Licencia

MIT. Consulta `../LICENSE`.
