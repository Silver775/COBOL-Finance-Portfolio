# STLMTNET

**[Read this documentation in English](README.en.md)**

**Neteo de obligaciones de pago por contraparte y divisa**

STLMTNET procesa un lote de obligaciones ficticias de cobro (`RECEIVE`) y pago (`PAY`), acumula ambos lados por pareja contraparte/divisa y publica la posición neta de cada pareja junto con las obligaciones rechazadas y su motivo.

> Proyecto educativo de portfolio. No ejecuta pagos, no liquida operaciones y no se ha validado para banca de producción ni en IBM z/OS.

## Funcionalidad

- Exige exactamente cinco campos delimitados por `|` por cada obligación.
- Valida `OBLIGATION_ID` (1 a 16 caracteres, sin espacios), `COUNTERPARTY_ID` (1 a 12 caracteres, sin espacios), una divisa de 3 letras, la dirección `RECEIVE` o `PAY` y un importe de 12 dígitos en céntimos mayor que cero.
- Normaliza a mayúsculas la divisa y la dirección.
- Netea por pareja `(COUNTERPARTY_ID, CURRENCY)` sin compensar entre contrapartes ni entre divisas distintas.
- Calcula al final `RECEIVE`, `PAY` o `FLAT` y el importe neto.
- Detecta identificadores de obligación duplicados entre las obligaciones aceptadas.
- Separa las obligaciones válidas de las rechazadas con motivos de rechazo estables.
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

Con los datos de ejemplo incluidos (7 obligaciones válidas y 1 rechazada), `./run.sh` termina con código de retorno `4` y genera 4 posiciones.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno bancario de producción.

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

- Cada pareja `(COUNTERPARTY_ID, CURRENCY)` forma una posición independiente.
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

## Resultados con los datos de ejemplo

Con las ocho líneas de ejemplo (siete obligaciones válidas y una rechazada):

- `CP-ALPHA|EUR`: `RECEIVE` 15 000 000, `PAY` 5 000 000, neto `RECEIVE` 10 000 000, 2 obligaciones.
- `CP-ALPHA|USD`: `PAY` 3 000 000, neto `PAY` 3 000 000, 1 obligación.
- `CP-BETA|EUR`: `RECEIVE` 2 000 000, `PAY` 2 000 000, neto `FLAT` 0, 2 obligaciones.
- `CP-GAMMA|GBP`: `RECEIVE` 1 250 000, `PAY` 1 000 000, neto `RECEIVE` 250 000, 2 obligaciones.
- Rechazo: `OBL-2026-008|AMOUNT_MUST_BE_POSITIVE`.

La ejecución termina con código `4`.

## Estructura

- `src/STLMTNET.cbl`: programa COBOL.
- `data/obligations.dat`: lote ficticio de ejemplo.
- `output/`: destino de resultados.
- `tests/test_stlmtnet.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/stlmtnet-build.yml` instala GnuCOBOL en un runner Ubuntu, compila STLMTNET, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`OBLDD`, `POSDD`, `REJDD`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Solo se admiten las direcciones `RECEIVE` y `PAY` y una única divisa por obligación.
- No hay fechas de valor, liquidación, intereses, neteo multilateral, compensación entre divisas ni integración con sistemas de pagos.
- Las posiciones no se ordenan alfabéticamente: conservan el orden de primera aparición.
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- No hay persistencia, auditoría ni control de concurrencia; el programa procesa un único fichero secuencial de entrada.
- Los datos incluidos son ficticios y no representan contrapartes, cuentas ni operaciones reales.

## Licencia

MIT. Consulta `../LICENSE`.
