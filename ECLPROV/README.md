# ECLPROV

**[Read this documentation in English](README.en.md)**

**Provisión de pérdida crediticia esperada por etapa de riesgo**

ECLPROV calcula provisiones ficticias de pérdida crediticia esperada (ECL) para préstamos a partir de parámetros de PD y LGD por etapa. Clasifica cada préstamo en etapa 1, 2 o 3 según los días vencidos, calcula la exposición no cubierta por el colateral y publica un fichero de provisiones y otro de préstamos rechazados.

> Proyecto educativo de portfolio. No constituye un modelo IFRS 9, no contabiliza provisiones y no se ha validado para banca de producción ni en IBM z/OS.

## Funcionalidad

- Carga y valida `data/ecl_parameters.dat` con PD y LGD en puntos básicos para las etapas 1, 2 y 3; una línea inválida o una etapa duplicada detiene la ejecución con código `12`.
- Exige exactamente cinco campos delimitados por `|` por cada préstamo.
- Valida `LOAN_ID` (1 a 16 caracteres, sin espacios), `CUSTOMER_ID` (1 a 12 caracteres, sin espacios), `DAYS_PAST_DUE` (4 dígitos), `EAD` (12 dígitos mayor que cero) y `COLLATERAL` (12 dígitos, cero permitido).
- Clasifica en etapa `1` (`DAYS_PAST_DUE = 0`), etapa `2` (`1` a `89` días) o etapa `3` (`90` días o más).
- Calcula la exposición no cubierta como `max(EAD − COLLATERAL, 0)`.
- Calcula la provisión con la PD y la LGD configuradas para la etapa, mediante aritmética entera en céntimos.
- Detecta identificadores de préstamo duplicados entre los aceptados y rechaza préstamos cuya etapa no tenga parámetro configurado.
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

Con los datos de ejemplo incluidos (3 parámetros, 5 préstamos válidos y 3 rechazados), `./run.sh` termina con código de retorno `4`, con una provisión total de 3 780 céntimos.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno bancario de producción.

## Formato de entrada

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

Las líneas vacías se ignoran. Los espacios exteriores se recortan antes de validar. Una línea mal formada, un valor fuera de rango o una etapa duplicada detienen la ejecución con código `12`.

### Préstamos

`data/loan_exposures.dat` es texto delimitado por `|` sin cabecera y con exactamente cinco campos por línea:

```text
LOAN_ID|CUSTOMER_ID|DAYS_PAST_DUE|EAD|COLLATERAL
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `LOAN_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre préstamos aceptados |
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `DAYS_PAST_DUE` | Exactamente 4 dígitos | Días vencidos (entero no negativo `0000` a `9999`) |
| `EAD` | Exactamente 12 dígitos | Exposición en céntimos; mayor que cero |
| `COLLATERAL` | Exactamente 12 dígitos | Colateral en céntimos; cero permitido; puede superar la EAD |

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `LOAN_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo.

## Clasificación por etapa y cálculo de la provisión

La etapa se determina con los días vencidos:

| Condición (`DAYS_PAST_DUE`) | Etapa |
|---|---|
| `0` | `1` |
| `1` a `89` | `2` |
| `90` o más | `3` |

Después se buscan los parámetros de la etapa en el catálogo cargado. Si no existen, el préstamo se rechaza con `STAGE_NOT_CONFIGURED` (no es un error fatal).

```text
unsecured = max(EAD − COLLATERAL, 0)
pd_amount = (unsecured × PD_BPS + 5000) / 10000
ecl = (pd_amount × LGD_BPS + 5000) / 10000
```

La división es entera en céntimos; el sumando `5000` aplica redondeo al céntimo más próximo sobre el resultado de la división por `10000`. `ECL_CENTS` puede ser `0` en exposiciones pequeñas.

`output/ecl_provisions.dat` incluye cabecera y una línea por préstamo aceptado:

```text
LOAN_ID|CUSTOMER_ID|STAGE|EAD_CENTS|COLLATERAL_CENTS|UNSECURED_CENTS|PD_BPS|LGD_BPS|ECL_CENTS
```

`output/rejected_loans.dat` contiene `LOAN_ID|REASON`.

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
- Tabla de préstamos aceptados para detección de duplicados: máximo 500. Al superarla, la fila afectada se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`).
- La comprobación de duplicado se realiza antes que la de capacidad.

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con uno o más préstamos rechazados |
| `8` | Se alcanzó el límite de 500 préstamos aceptados (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o parámetro inválido o duplicado en el catálogo |

## Resultados con los datos de ejemplo

Parámetros cargados: etapa `1` (`PD=00050`, `LGD=00450`), etapa `2` (`PD=00200`, `LGD=00600`) y etapa `3` (`PD=01000`, `LGD=00800`).

| Préstamo | Cliente | Días | Etapa | EAD | Colateral | No cubierta | PD | LGD | ECL |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `LOAN-001` | `CUST-ALPHA` | 0 | 1 | 1000000 | 200000 | 800000 | 00050 | 00450 | 180 |
| `LOAN-002` | `CUST-BETA` | 15 | 2 | 2000000 | 500000 | 1500000 | 00200 | 00600 | 1800 |
| `LOAN-003` | `CUST-GAMMA` | 90 | 3 | 3000000 | 3500000 | 0 | 01000 | 00800 | 0 |
| `LOAN-004` | `CUST-DELTA` | 45 | 2 | 1500000 | 0 | 1500000 | 00200 | 00600 | 1800 |
| `LOAN-005` | `CUST-EPS` | 30 | 2 | 1 | 0 | 1 | 00200 | 00600 | 0 |

- Rechazos: `LOAN-006|EXPECTED_5_FIELDS`, `LOAN-007|EAD_MUST_BE_POSITIVE` y `LOAN-008|EXPECTED_5_FIELDS`.
- Préstamos válidos: `5`; rechazados: `3`.
- Distribución por etapa: etapa 1 = `1`, etapa 2 = `3`, etapa 3 = `1`.
- EAD total: `7500001` céntimos; exposición no cubierta total: `3800001` céntimos; provisión total: `3780` céntimos.
- Código de retorno: `4`.

## Estructura

- `src/ECLPROV.cbl`: programa COBOL.
- `data/ecl_parameters.dat`, `data/loan_exposures.dat`: entradas ficticias de ejemplo.
- `output/`: destino de resultados.
- `tests/test_eclprov.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/eclprov-build.yml` instala GnuCOBOL en un runner Ubuntu, compila ECLPROV, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`PARAMDD`, `LOANDD`, `PROVDD`, `REJDD`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Modelo educativo simplificado: etapa determinada solo por días vencidos; no hay criterios de deterioro significativo, datos prospectivos, escenarios macroeconómicos ni múltiples horizontes.
- PD y LGD son parámetros fijos por etapa; no hay curación, recuperaciones, garantías distintas del colateral ni descontado de flujos.
- Solo se maneja una medida monetaria en céntimos, sin divisas ni impuestos.
- No hay contabilización, ajuste por devengo, conciliación ni persistencia; las tablas tienen límites fijos (3 etapas y 500 préstamos aceptados).
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- Los datos incluidos son ficticios y no representan préstamos, clientes ni parámetros reales.

## Licencia

MIT. Consulta `../LICENSE`.
