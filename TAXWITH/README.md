# TAXWITH

**[Read this documentation in English](README.en.md)**

**Retención fiscal sobre pagos de rentas con tasas estatutarias y de tratado**

TAXWITH procesa un lote de pagos ficticios de dividendos, intereses y royalties, carga una tabla de tasas estatutarias por tipo de renta y residencia, aplica opcionalmente una tasa de tratado a no residentes y calcula la retención con aritmética entera exacta y redondeo half-up. Separa los pagos válidos de los rechazados con motivos estables.

> Proyecto educativo de portfolio. No presenta declaraciones, no ingresa impuestos y no se ha validado para producción fiscal ni en IBM z/OS.

## Funcionalidad

- Carga `data/withholding_rates.dat` con tasas por `(INCOME_TYPE, RESIDENCY)`; una línea mal formada, una clave duplicada o superar 20 entradas detiene la ejecución con código `12`.
- Exige exactamente seis campos delimitados por `|` por cada pago.
- Valida `PAYMENT_ID` (1 a 16 caracteres, sin espacios), `PAYEE_ID` (1 a 12 caracteres, sin espacios), tipo de renta (`DIVIDEND`, `INTEREST` o `ROYALTY`), bruto de 12 dígitos en céntimos mayor que cero, residencia (`DOMESTIC` o `NON_RESIDENT`) y tasa de tratado de 5 dígitos (`00000` a `10000`).
- Normaliza tipo de renta y residencia a mayúsculas.
- Aplica la tasa estatutaria o, para no residentes con tratado, la tasa de tratado si no supera la estatutaria.
- Calcula la retención half-up con aritmética entera exacta y el neto como bruto menos retención.
- Rechaza tasas de tratado aplicadas a pagos domésticos, combinaciones sin tasa configurada y tratados superiores a la tasa estatutaria.
- Detecta identificadores de pago duplicados entre los pagos aceptados.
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

Con los datos de ejemplo incluidos (4 pagos válidos y 1 rechazado), `./run.sh` termina con código de retorno `4`, una retención total de 2 850 005 céntimos y un neto total de 14 150 025 céntimos.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno fiscal de producción.

## Formatos de entrada

### Tabla de tasas

`data/withholding_rates.dat` es texto delimitado por `|` sin cabecera y con tres campos por línea (`INCOME_TYPE|RESIDENCY|RATE_BPS`). Las líneas vacías se ignoran. La tasa se expresa en puntos básicos (`01500` = 15,00 %). No se admiten claves duplicadas.

### Pagos

`data/income_payments.dat` es texto delimitado por `|` sin cabecera y con exactamente seis campos por línea:

```text
PAYMENT_ID|PAYEE_ID|INCOME_TYPE|GROSS_CENTS|RESIDENCY|TREATY_RATE_BPS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `PAYMENT_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre pagos aceptados |
| `PAYEE_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `INCOME_TYPE` | `DIVIDEND`, `INTEREST` o `ROYALTY` | Longitud máxima 10; se normaliza a mayúsculas |
| `GROSS_CENTS` | Exactamente 12 dígitos | Mayor que cero; importe bruto en céntimos |
| `RESIDENCY` | `DOMESTIC` o `NON_RESIDENT` | Longitud máxima 12; se normaliza a mayúsculas |
| `TREATY_RATE_BPS` | Exactamente 5 dígitos | Entre `00000` y `10000`; `00000` significa sin tratado |

Los registros de entrada se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `PAYMENT_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo.

## Cálculo y salida

- Para `DOMESTIC`, la tasa de tratado debe ser `00000` y se aplica la tasa estatutaria.
- Para `NON_RESIDENT`, una tasa de tratado mayor que cero sustituye a la estatutaria si no la supera; si la supera, el pago se rechaza con `TREATY_RATE_EXCEEDS_STATUTORY`. Con `00000` se aplica la estatutaria.
- Sin entrada para la pareja `(INCOME_TYPE, RESIDENCY)`, el pago se rechaza con `NO_RATE_CONFIGURED`.

```text
tax_cents = (gross_cents × effective_rate_bps + 5000) / 10000
net_cents = gross_cents − tax_cents
```

La división es entera; sumar `5000` implementa el redondeo half-up sin coma flotante.

`output/withholding_postings.dat` incluye cabecera y una línea por pago válido:

```text
PAYMENT_ID|PAYEE_ID|INCOME_TYPE|GROSS_CENTS|RESIDENCY|RATE_BPS|TAX_CENTS|NET_CENTS
```

`GROSS_CENTS` (12 dígitos), `RATE_BPS` (5 dígitos), `TAX_CENTS` (14 dígitos) y `NET_CENTS` (14 dígitos) se escriben con ceros a la izquierda. `RATE_BPS` es la tasa efectiva aplicada. `output/rejected_payments.dat` contiene `PAYMENT_ID|REASON`.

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
9. `TREATY_NOT_APPLICABLE`: pago `DOMESTIC` con tasa de tratado distinta de cero.
10. `NO_RATE_CONFIGURED`: no hay tasa estatutaria para la combinación.
11. `TREATY_RATE_EXCEEDS_STATUTORY`: tratado de no residente superior a la estatutaria.
12. `DUPLICATE_PAYMENT_ID`: identificador ya aceptado en una fila anterior.
13. `CAPACITY_EXCEEDED`: límite de 500 pagos aceptados.

## Límites de tabla y códigos de retorno

- Tabla de tasas: máximo 20 entradas sin claves duplicadas; un exceso o una línea inválida es un error fatal (`12`).
- Tabla de pagos aceptados: máximo 500. Al superarlo, la fila afectada se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`).

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin pagos rechazados ni desbordamiento de tabla |
| `4` | Lote procesado con uno o más pagos rechazados |
| `8` | Se alcanzó el límite de pagos aceptados (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o tabla de tasas inválida |

## Resultados con los datos de ejemplo

- `PAY-2026-001`: dividendo doméstico, bruto `10000000`, tasa `01500`, retención `1500000`, neto `8500000`.
- `PAY-2026-002`: interés de no residente con tratado `01500`, bruto `5000000`, retención `750000`, neto `4250000`.
- `PAY-2026-003`: royalty de no residente sin tratado, tasa `03000`, bruto `2000000`, retención `600000`, neto `1400000`.
- `PAY-2026-004`: dividendo doméstico de `30` céntimos, retención half-up `5`, neto `25`.
- Rechazo: `PAY-2026-005|TREATY_RATE_EXCEEDS_STATUTORY`.

Totales: bruto `17000030`, retención `2850005`, neto `14150025` céntimos. Código de retorno `4`.

## Estructura

- `src/TAXWITH.cbl`: programa COBOL.
- `data/withholding_rates.dat`, `data/income_payments.dat`: entradas ficticias de ejemplo.
- `output/`: destino de resultados.
- `tests/test_taxwith.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/taxwith-build.yml` instala GnuCOBOL en un runner Ubuntu, compila TAXWITH, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`RATEDD`, `PAYDD`, `POSTDD`, `REJDD`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Solo se admiten los tipos `DIVIDEND`, `INTEREST` y `ROYALTY`, las residencias `DOMESTIC` y `NON_RESIDENT` y una tasa por pareja.
- No hay convenios por país, tramos, mínimos exentos, retenciones acumuladas por beneficiario, declaraciones, ingresos tributarios ni integración con sistemas fiscales.
- No se maneja divisa, cambio ni redondeo distinto del half-up.
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- No hay persistencia, auditoría ni control de concurrencia; la tabla de tasas se recarga en cada ejecución.
- Los datos incluidos son ficticios y no representan pagos, beneficiarios ni obligaciones fiscales reales.

## Licencia

MIT. Consulta `../LICENSE`.
