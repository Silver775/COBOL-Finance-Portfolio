# LIMITMON

**[Read this documentation in English](README.en.md)**

**Monitorización de límites de crédito y exposición con divisas**

LIMITMON monitoriza límites de crédito por cliente y agrega exposiciones en distintas divisas convirtiéndolas a céntimos de euro con tipos de cambio enteros. Carga en tablas internas las divisas y los clientes, acumula las exposiciones válidas por cliente, calcula la utilización en puntos básicos y marca cada cliente como `OVER_LIMIT` o `WITHIN_LIMIT`. Los registros inválidos se separan en un fichero de rechazos con su origen y motivo.

> Proyecto educativo de portfolio. No es un sistema de riesgo de producción, no consulta sistemas de la entidad ni modela divisas de 0 o 3 decimales. No se ha validado en IBM z/OS ni en un entorno bancario real.

## Funcionalidad

- Carga hasta 50 divisas con su tipo de cambio y hasta 200 clientes con su límite en tablas internas `OCCURS`.
- Valida estructura (2, 3 y 4 campos), divisa de 3 letras, tipo de cambio de 7 dígitos positivo, identificador de cliente de 1 a 12 caracteres sin espacios, grado de riesgo `LOW`/`MEDIUM`/`HIGH`, límite de 12 dígitos positivo, identificador de exposición de 1 a 16 caracteres sin espacios e importe de 11 dígitos positivo.
- Normaliza divisas y grados de riesgo a mayúsculas; detecta divisas y clientes duplicados.
- Convierte cada exposición a céntimos de euro con aritmética entera y redondeo half-up: `(amount_minor × rate_micros + 500000) / 1000000`.
- Agrega las exposiciones por cliente, calcula la utilización en puntos básicos con redondeo half-up y clasifica con `OVER_LIMIT` (exposición estrictamente mayor que el límite) o `WITHIN_LIMIT`.
- Rechaza con `CAPACITY_EXCEEDED` las entradas que no caben en las tablas y devuelve el código `8`; satura la exposición acumulada en `80000000000000` céntimos como salvaguarda ante desbordamiento.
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

Con los datos de ejemplo incluidos (4 divisas y 4 clientes cargados, 6 exposiciones válidas, 1 cliente por encima del límite y 5 rechazos), `./run.sh` termina con código de retorno `4`.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno bancario de producción.

## Formatos de entrada

Todos los ficheros son texto delimitado por `|`, sin cabecera, y se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. El orden de carga es siempre divisas, clientes y exposiciones.

### `data/fx_rates.dat`

```text
CURRENCY|RATE_MICROS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `CURRENCY` | Exactamente 3 letras | Normalizada a mayúsculas; sin duplicados |
| `RATE_MICROS` | Exactamente 7 dígitos | Mayor que cero; millonésimas de euro por unidad mayor de la divisa |

`RATE_MICROS` indica cuántas millonésimas de euro vale una unidad mayor de la divisa: `1000000` es paridad (EUR), `0920000` equivale a 0,92 EUR por USD, `1170000` a 1,17 EUR por GBP y `1040000` a 1,04 EUR por CHF. El programa supone que todas las divisas de entrada tienen dos decimales (céntimos); en ese caso:

```text
eur_cents = (amount_minor × rate_micros + 500000) / 1000000
```

con división entera y redondeo half-up. No se admiten divisas de 0 o 3 decimales (JPY, KWD, etc.) ni spreads o fechas de vigencia. El euro debe estar presente en la tabla (`EUR|1000000`) para poder cargar exposiciones en euros.

### `data/customer_limits.dat`

```text
CUSTOMER_ID|RISK_GRADE|LIMIT_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores; sin duplicados; distingue mayúsculas |
| `RISK_GRADE` | `LOW`, `MEDIUM` o `HIGH` | Normalizado a mayúsculas; informativo |
| `LIMIT_CENTS` | Exactamente 12 dígitos | Mayor que cero; límite en céntimos de euro |

### `data/exposures.dat`

```text
EXPOSURE_ID|CUSTOMER_ID|CURRENCY|AMOUNT_MINOR
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `EXPOSURE_ID` | 1 a 16 | Obligatorio, sin espacios interiores |
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores; debe existir en la tabla de clientes |
| `CURRENCY` | Exactamente 3 letras | Normalizada a mayúsculas; debe existir en la tabla de divisas |
| `AMOUNT_MINOR` | Exactamente 11 dígitos | Mayor que cero; importe en céntimos de la divisa |

La comprobación de cliente se realiza antes que la de divisa; si el cliente o la divisa fueron rechazados en su carga, la exposición se rechaza con `UNKNOWN_CUSTOMER` o `UNKNOWN_CURRENCY`. Solo se acumula el total por cliente en euros.

## Utilización, estado y salida

Para cada cliente cargado, en orden de carga:

```text
utilization_bps = (exposure_eur_cents × 10000 + limit_eur_cents / 2) / limit_eur_cents
```

La división es entera y el resultado son puntos básicos redondeados half-up (`10000` bps = 100 % del límite). El estado es `OVER_LIMIT` si la exposición supera estrictamente el límite y `WITHIN_LIMIT` en caso contrario (incluida la utilización exactamente igual a 10000 bps). El grado de riesgo no altera el cálculo.

`output/limit_utilization.dat` contiene cabecera y una fila por cliente:

```text
CUSTOMER_ID|RISK_GRADE|LIMIT_EUR_CENTS|EXPOSURE_EUR_CENTS|UTILIZATION_BPS|STATUS
```

`LIMIT_EUR_CENTS` tiene 12 dígitos con ceros a la izquierda, `EXPOSURE_EUR_CENTS` 15 dígitos con ceros a la izquierda y `UTILIZATION_BPS` se escribe sin ceros a la izquierda. `RISK_GRADE` se emite en mayúsculas.

`output/rejected_records.dat` contiene cabecera y una fila por rechazo, en el orden de proceso (divisas, clientes y exposiciones):

```text
SOURCE|KEY|REASON
```

`SOURCE` es `RATE`, `LIMIT` o `EXPOSURE`. `KEY` es el primer campo del registro (divisa, identificador de cliente o identificador de exposición) recortado y limitado a 16 caracteres en la salida de rechazos. En los rechazos de exposiciones por cliente, `KEY` sigue siendo el identificador de la exposición.

### Resultados con los datos de ejemplo

```text
CUSTOMER_ID|RISK_GRADE|LIMIT_EUR_CENTS|EXPOSURE_EUR_CENTS|UTILIZATION_BPS|STATUS
CUST-001|LOW|000001000000|000000001152000|11520|OVER_LIMIT
CUST-002|MEDIUM|000005000000|000000003270000|6540|WITHIN_LIMIT
CUST-003|HIGH|000002000000|000000001040000|5200|WITHIN_LIMIT
CUST-004|LOW|000000500000|000000000000000|0|WITHIN_LIMIT
```

Rechazos: `RATE|JPY|RATE_MUST_BE_POSITIVE`, `LIMIT|BAD-CUST|LIMIT_MUST_BE_POSITIVE`, `EXPOSURE|EXP-2026-007|UNKNOWN_CURRENCY`, `EXPOSURE|EXP-2026-008|UNKNOWN_CUSTOMER` y `EXPOSURE|EXP-2026-009|AMOUNT_MUST_BE_11_DIGITS`. Código de retorno: `4`.

## Motivos de rechazo

Primer motivo aplicable según el orden de validación:

- `RATE`: `EMPTY_RECORD`, `EXPECTED_2_FIELDS`, `INVALID_CURRENCY`, `RATE_MUST_BE_7_DIGITS`, `RATE_MUST_BE_POSITIVE`, `DUPLICATE_CURRENCY`, `CAPACITY_EXCEEDED`.
- `LIMIT`: `EMPTY_RECORD`, `EXPECTED_3_FIELDS`, `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`, `INVALID_RISK_GRADE`, `LIMIT_MUST_BE_12_DIGITS`, `LIMIT_MUST_BE_POSITIVE`, `DUPLICATE_CUSTOMER_ID`, `CAPACITY_EXCEEDED`.
- `EXPOSURE`: `EMPTY_RECORD`, `EXPECTED_4_FIELDS`, `EXPOSURE_ID_REQUIRED`, `EXPOSURE_ID_TOO_LONG`, `EXPOSURE_ID_CONTAINS_SPACES`, `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`, `INVALID_CURRENCY`, `AMOUNT_MUST_BE_11_DIGITS`, `AMOUNT_MUST_BE_POSITIVE`, `UNKNOWN_CUSTOMER`, `UNKNOWN_CURRENCY`.

## Códigos de retorno

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos, sin excesos de límite y sin desbordamientos |
| `4` | Lote procesado con uno o más registros rechazados o con algún cliente `OVER_LIMIT` |
| `8` | Desbordamiento de capacidad de las tablas (más de 50 divisas o 200 clientes) o saturación de una exposición acumulada |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros |

Precedencia: `12` sobre `8`, `8` sobre `4`, `4` sobre `0`. La saturación de exposición acumulada se produce si un cliente supera `80000000000000` céntimos: la exposición se limita a ese valor y se activa el código `8` sin generar un rechazo adicional.

## Estructura

- `src/LIMITMON.cbl`: programa COBOL.
- `data/fx_rates.dat`, `data/customer_limits.dat`, `data/exposures.dat`: entradas ficticias de ejemplo.
- `output/`: destino de resultados.
- `tests/test_limitmon.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/limitmon-build.yml` instala GnuCOBOL en un runner Ubuntu, compila LIMITMON, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`FXIN`, `LIMITIN`, `EXPOIN`, `UTILOUT`, `REJOUT`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Solo se admiten divisas con dos decimales; la conversión no modela JPY (0 decimales), KWD (3 decimales), spreads, fechas de vigencia ni tipos múltiples.
- El tipo de cambio y los límites se cargan en tablas en memoria de capacidad fija (50 divisas y 200 clientes); al superarlas se rechaza con `CAPACITY_EXCEEDED` y código `8`.
- No hay límites por producto, sector o grupo, ni compensación de posiciones; el grado de riesgo es informativo.
- Cada exposición se redondea a céntimos de euro antes de agregar; no se conserva el detalle de exposiciones.
- En `rejected_records.dat`, la clave se trunca a 16 caracteres cuando el valor original es más largo.
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- No hay persistencia, auditoría ni control de concurrencia; el programa procesa tres ficheros secuenciales de entrada.
- Los datos incluidos son ficticios y no representan clientes, límites, divisas ni exposiciones reales.

## Licencia

MIT. Consulta `../LICENSE`.
