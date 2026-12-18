# FEEBILL

**[Read this documentation in English](README.en.md)**

**Facturación mensual de comisiones de cuentas**

FEEBILL calcula comisiones mensuales ficticias para cuentas bancarias a partir de un catálogo de planes tarifarios. Combina cuota base, cargo por exceso de transacciones, tope máximo y exención por saldo medio mínimo, y publica un fichero de liquidaciones y otro de cuentas rechazadas.

> Proyecto educativo de portfolio. No cobra comisiones reales, no modifica cuentas y no se ha validado para banca de producción ni en IBM z/OS.

## Funcionalidad

- Carga y valida el catálogo `data/fee_plans.dat` (máximo 20 planes); una línea inválida, un plan duplicado o un exceso de planes detiene la ejecución con código `12`.
- Exige exactamente seis campos delimitados por `|` por cada cuenta.
- Valida `ACCOUNT_ID` (1 a 16 caracteres, sin espacios), `CUSTOMER_ID` (1 a 12 caracteres, sin espacios) y `PLAN_ID` (1 a 10 caracteres, sin espacios).
- Valida `AVG_BALANCE_CENTS` como 12 dígitos, `TXN_COUNT` como 4 dígitos y `STATUS` como `ACTIVE` o `INACTIVE` (insensible a mayúsculas y con recorte de espacios exteriores).
- Calcula `USAGE_FEE_CENTS` solo por las transacciones que exceden las incluidas en el plan.
- Aplica el tope `CAP_CENTS` al importe total y, después, exime la comisión cuando el saldo medio alcanza `MIN_BALANCE_CENTS`.
- Detecta cuentas duplicadas entre las aceptadas y rechaza las cuentas inactivas o con plan inexistente.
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

Con los datos de ejemplo incluidos (3 planes, 6 cuentas válidas y 2 rechazadas), `./run.sh` termina con código de retorno `4`, 2 cuentas exentas y un importe total facturado de 9 325 céntimos.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno bancario de producción.

## Formato de entrada

### Planes tarifarios

`data/fee_plans.dat` es texto delimitado por `|` sin cabecera y con exactamente seis campos por línea:

```text
PLAN_ID|MONTHLY_FEE_CENTS|MIN_BALANCE_CENTS|INCLUDED_TXNS|TXN_FEE_CENTS|CAP_CENTS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `PLAN_ID` | 1 a 10 | Obligatorio, sin espacios interiores; único |
| `MONTHLY_FEE_CENTS` | Exactamente 12 dígitos | Cuota base mensual en céntimos |
| `MIN_BALANCE_CENTS` | Exactamente 12 dígitos | Saldo medio mínimo para exención, en céntimos |
| `INCLUDED_TXNS` | Exactamente 4 dígitos | Número de transacciones incluidas en la cuota base |
| `TXN_FEE_CENTS` | Exactamente 8 dígitos | Precio por transacción excedente, en céntimos |
| `CAP_CENTS` | Exactamente 12 dígitos | Tope máximo de la comisión total, en céntimos |

Las líneas vacías se ignoran. Los espacios exteriores se recortan antes de validar. Los valores son numéricos sin signo y se interpretan como enteros no negativos en céntimos. Si una línea no cumple el formato, si un `PLAN_ID` se repite o si hay más de 20 planes, la ejecución termina con código `12`.

### Cuentas

`data/accounts.dat` es texto delimitado por `|` sin cabecera y con exactamente seis campos por línea:

```text
ACCOUNT_ID|CUSTOMER_ID|PLAN_ID|AVG_BALANCE_CENTS|TXN_COUNT|STATUS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `ACCOUNT_ID` | 1 a 16 | Obligatorio, sin espacios interiores; único entre cuentas aceptadas |
| `CUSTOMER_ID` | 1 a 12 | Obligatorio, sin espacios interiores |
| `PLAN_ID` | 1 a 10 | Obligatorio, sin espacios interiores; debe existir en el catálogo |
| `AVG_BALANCE_CENTS` | Exactamente 12 dígitos | Saldo medio en céntimos |
| `TXN_COUNT` | Exactamente 4 dígitos | Número de transacciones del periodo |
| `STATUS` | `ACTIVE` o `INACTIVE` | Recortado y convertido a mayúsculas antes de comparar |

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `ACCOUNT_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo.

## Cálculo y formato de salida

```text
excess_txns = max(TXN_COUNT − INCLUDED_TXNS, 0)
USAGE_FEE_CENTS = excess_txns × TXN_FEE_CENTS
subtotal = MONTHLY_FEE_CENTS + USAGE_FEE_CENTS
TOTAL_FEE_CENTS = min(subtotal, CAP_CENTS)
if AVG_BALANCE_CENTS >= MIN_BALANCE_CENTS:
    TOTAL_FEE_CENTS = 0
    WAIVER = MIN_BALANCE
else:
    WAIVER = NONE
```

`BASE_FEE_CENTS` y `USAGE_FEE_CENTS` conservan los importes calculados antes del tope y de la exención; `TOTAL_FEE_CENTS` es el importe final facturable tras aplicar el tope y, en su caso, la exención.

`output/fee_postings.dat` incluye cabecera y una línea por cuenta aceptada:

```text
ACCOUNT_ID|CUSTOMER_ID|PLAN_ID|AVG_BALANCE_CENTS|TXN_COUNT|BASE_FEE_CENTS|USAGE_FEE_CENTS|TOTAL_FEE_CENTS|WAIVER
```

`output/rejected_accounts.dat` contiene `ACCOUNT_ID|REASON`.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_6_FIELDS`: número de separadores distinto de 5 o más de seis campos.
3. `ACCOUNT_ID_REQUIRED`, `ACCOUNT_ID_TOO_LONG`, `ACCOUNT_ID_CONTAINS_SPACES`.
4. `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`.
5. `PLAN_ID_REQUIRED`, `PLAN_ID_TOO_LONG`, `PLAN_ID_CONTAINS_SPACES`.
6. `AVG_BALANCE_MUST_BE_12_DIGITS`.
7. `TXN_COUNT_MUST_BE_4_DIGITS`.
8. `INVALID_STATUS`.
9. `PLAN_NOT_FOUND`: el plan no existe en el catálogo.
10. `ACCOUNT_INACTIVE`: estado `INACTIVE`.
11. `DUPLICATE_ACCOUNT_ID`: identificador ya aceptado en una fila anterior.
12. `CAPACITY_EXCEEDED`: límite de 500 cuentas aceptadas en la tabla de duplicados.

## Límites de tablas y códigos de retorno

- Catálogo de planes: máximo 20; superarlo o cargar una línea inválida o duplicada es un error fatal con código `12`.
- Tabla de cuentas aceptadas para detección de duplicados: máximo 500. Al superarla, la fila afectada se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`).
- La comprobación de duplicado se realiza antes que la de capacidad.

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con una o más cuentas rechazadas |
| `8` | Se alcanzó un límite de tabla de cuentas (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o plan inválido, duplicado o excesivo en el catálogo |

## Resultados con los datos de ejemplo

Planes cargados: `BASIC`, `PREMIUM` y `SIMPLE`.

| Cuenta | Cliente | Plan | Saldo medio | Transacciones | Base | Uso | Total | Exención |
|---|---|---|---:|---:|---:|---:|---:|---|
| `ACC-001` | `CUST-ALPHA` | `BASIC` | 250000 | 8 | 1000 | 150 | 0 | `MIN_BALANCE` |
| `ACC-002` | `CUST-BETA` | `PREMIUM` | 100000 | 25 | 2500 | 125 | 2625 | `NONE` |
| `ACC-003` | `CUST-GAMMA` | `SIMPLE` | 60000 | 10 | 500 | 700 | 1200 | `NONE` |
| `ACC-004` | `CUST-DELTA` | `BASIC` | 0 | 100 | 1000 | 4750 | 5000 | `NONE` |
| `ACC-007` | `CUST-ETA` | `PREMIUM` | 600000 | 21 | 2500 | 25 | 0 | `MIN_BALANCE` |
| `ACC-008` | `CUST-THETA` | `SIMPLE` | 10000 | 3 | 500 | 0 | 500 | `NONE` |

- En `ACC-004`, la suma base más uso (5750) queda limitada al tope de `BASIC` (5000).
- Rechazos: `ACC-005|ACCOUNT_INACTIVE` y `ACC-006|PLAN_NOT_FOUND`.
- Cuentas válidas: `6`; rechazadas: `2`; exentas: `2`.
- Base total: `8000` céntimos; uso total: `5750` céntimos; facturado total: `9325` céntimos.
- Código de retorno: `4`.

## Estructura

- `src/FEEBILL.cbl`: programa COBOL.
- `data/fee_plans.dat`, `data/accounts.dat`: entradas ficticias de ejemplo.
- `output/`: destino de resultados.
- `tests/test_feebill.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/feebill-build.yml` instala GnuCOBOL en un runner Ubuntu, compila FEEBILL, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`PLANDD`, `ACCTDD`, `POSTDD`, `REJDD`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Solo se maneja una medida monetaria en céntimos; no hay divisas, tipo de cambio ni impuestos.
- No hay prorrateo por altas o bajas de cuentas dentro del periodo, intereses de descubierto, comisiones por inactividad ni contabilización real de cargos.
- El periodo es una única ejecución mensual y no hay histórico, persistencia, auditoría ni control de concurrencia.
- Las tablas tienen límites fijos (20 planes y 500 cuentas aceptadas).
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- Los datos incluidos son ficticios y no representan planes, clientes ni cuentas reales.

## Licencia

MIT. Consulta `../LICENSE`.
