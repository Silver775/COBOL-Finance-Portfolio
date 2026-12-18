# CASHFLOW

**[Read this documentation in English](README.en.md)**

**Previsión de liquidez y saldo acumulado por cuenta**

CASHFLOW procesa un lote ficticio de movimientos de caja sobre saldos iniciales por cuenta, aplica cada movimiento en orden de fichero y publica una proyección con el saldo resultante y su estado (`OK` o `OVERDRAFT`), además de un fichero de movimientos rechazados.

> Proyecto educativo de portfolio. No ejecuta pagos, no mueve dinero real y no se ha validado para banca de producción ni en IBM z/OS.

## Funcionalidad

- Lee la fecha de proceso (`YYYYMMDD`) de `data/process_date.dat`; si el fichero falta, está vacío o la fecha es inválida, la ejecución termina con código `12`.
- Carga y valida `data/opening_balances.dat` (máximo 100 cuentas); una línea inválida, una cuenta duplicada o un exceso de cuentas detiene la ejecución con código `12`.
- Exige exactamente seis campos delimitados por `|` por cada movimiento.
- Valida `ITEM_ID` (1 a 16 caracteres, sin espacios), `ACCOUNT_ID` (1 a 16 caracteres, sin espacios), `CURRENCY` (3 letras, normalizada a mayúsculas), `VALUE_DATE` (fecha real `YYYYMMDD` no anterior a la fecha de proceso), `DIRECTION` (`IN` u `OUT`) y `AMOUNT_CENTS` (12 dígitos mayor que cero).
- Comprueba que la cuenta existe y que la divisa del movimiento coincide con la de la cuenta.
- Detecta identificadores de movimiento duplicados entre los aceptados.
- Acumula los movimientos válidos sobre el saldo de cada cuenta en el orden del fichero y marca descubiertos cuando el saldo queda negativo.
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

Con los datos de ejemplo incluidos (3 cuentas, 7 movimientos válidos y 7 rechazados), `./run.sh` termina con código de retorno `4`, 2 cuentas en descubierto y unas salidas totales de 2 200 050 céntimos.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno bancario de producción.

## Formato de entrada

### Fecha de proceso

`data/process_date.dat` contiene en su primera línea una fecha `YYYYMMDD` (las líneas adicionales se ignoran). Los espacios finales se recortan y el valor debe tener exactamente 8 caracteres. El año mínimo aceptado es 1601 y los años bisiestos siguen la regla gregoriana. Si el fichero falta, está vacío o la fecha no es real, la ejecución termina con código `12`.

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

Las líneas vacías se ignoran. Una línea mal formada, una cuenta duplicada o más de 100 cuentas detienen la ejecución con código `12`.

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

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `ITEM_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo.

## Procesamiento y formato de salida

Los movimientos se aplican en el orden en que aparecen en `data/cash_items.dat` (no se reordenan por `VALUE_DATE`):

```text
if DIRECTION = IN:  balance = balance + AMOUNT_CENTS
if DIRECTION = OUT: balance = balance − AMOUNT_CENTS
```

Para cada movimiento válido se escribe una línea en `output/cashflow_projection.dat`:

```text
ITEM_ID|ACCOUNT_ID|CURRENCY|VALUE_DATE|DIRECTION|AMOUNT_CENTS|BALANCE_AFTER_CENTS|BALANCE_STATUS
```

- Si el saldo resultante es negativo, `BALANCE_STATUS` es `OVERDRAFT` y `BALANCE_AFTER_CENTS` muestra el valor absoluto del saldo.
- Si el saldo resultante es mayor o igual que cero, `BALANCE_STATUS` es `OK` y `BALANCE_AFTER_CENTS` muestra el saldo.
- `BALANCE_AFTER_CENTS` se escribe con 15 dígitos; `AMOUNT_CENTS` con 12 dígitos.
- Una cuenta se contabiliza como «en descubierto» en el resumen si su saldo fue negativo en algún movimiento válido, aunque un movimiento posterior lo reponga.

`output/rejected_items.dat` contiene `ITEM_ID|REASON`.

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

- Tabla de cuentas iniciales: máximo 100; superarlo, cargar una línea inválida o duplicar una cuenta es un error fatal con código `12`.
- Tabla de movimientos aceptados para detección de duplicados: máximo 500. Al superarla, la fila afectada se rechaza con `CAPACITY_EXCEEDED` y la ejecución termina con código `8` (salvo error fatal, que prevalece con `12`).
- La comprobación de duplicado se realiza antes que la de capacidad.

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin rechazos ni desbordamiento de tablas |
| `4` | Lote procesado con uno o más movimientos rechazados |
| `8` | Se alcanzó el límite de 500 movimientos aceptados (`CAPACITY_EXCEEDED`) |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, fecha de proceso ausente, vacía o inválida, o error en los saldos iniciales |

## Resultados con los datos de ejemplo

Fecha de proceso: `20261231`.

| Cuenta | Divisa | Saldo inicial |
|---|---|---:|
| `ACC-001` | `EUR` | 1000000 |
| `ACC-002` | `USD` | 500000 |
| `ACC-003` | `EUR` | 100000 |

Movimientos aceptados:

| Movimiento | Cuenta | Fecha valor | Dirección | Importe | Saldo tras movimiento | Estado |
|---|---|---|---:|---:|---:|---|
| `CF-001` | `ACC-001` | 20270105 | `IN` | 250000 | 1250000 | `OK` |
| `CF-002` | `ACC-001` | 20270110 | `OUT` | 500000 | 750000 | `OK` |
| `CF-003` | `ACC-001` | 20270115 | `OUT` | 1000000 | 250000 | `OVERDRAFT` |
| `CF-004` | `ACC-002` | 20270120 | `IN` | 100000 | 600000 | `OK` |
| `CF-005` | `ACC-002` | 20270125 | `OUT` | 700000 | 100000 | `OVERDRAFT` |
| `CF-006` | `ACC-003` | 20270101 | `IN` | 1 | 100001 | `OK` |
| `CF-009` | `ACC-003` | 20261231 | `OUT` | 50 | 99951 | `OK` |

- En `CF-003` el saldo real queda en −250000 y se informa `250000` con `OVERDRAFT`; en `CF-005` el saldo real queda en −100000 y se informa `100000` con `OVERDRAFT`.
- `CF-009` tiene fecha valor igual a la fecha de proceso y se acepta.
- Rechazos: `CF-007|ACCOUNT_NOT_FOUND`, `CF-008|CURRENCY_MISMATCH`, `CF-010|VALUE_DATE_BEFORE_PROCESS`, `CF-011|INVALID_VALUE_DATE`, `CF-012|INVALID_DIRECTION`, `CF-013|AMOUNT_MUST_BE_POSITIVE` y `CF-001|DUPLICATE_ITEM_ID`.
- Movimientos válidos: `7`; rechazados: `7`.
- Entradas totales: `350001` céntimos; salidas totales: `2200050` céntimos; cuentas en descubierto: `2`.
- Código de retorno: `4`.

## Estructura

- `src/CASHFLOW.cbl`: programa COBOL.
- `data/process_date.dat`, `data/opening_balances.dat`, `data/cash_items.dat`: entradas ficticias de ejemplo.
- `output/`: destino de resultados.
- `tests/test_cashflow.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/cashflow-build.yml` instala GnuCOBOL en un runner Ubuntu, compila CASHFLOW, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`PROCDD`, `OPENDD`, `ITEMDD`, `PROJDD`, `REJDD`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Solo se maneja una medida monetaria en céntimos por cuenta; la divisa es una etiqueta de control de tres letras y no se convierte entre divisas.
- No hay ordenación por fecha valor, cámaras de compensación, saldos mínimos, límites de crédito, intereses ni conciliación bancaria.
- El saldo es una proyección acumulada en memoria; no se generan asientos contables, no hay persistencia, auditoría ni control de concurrencia.
- Las tablas tienen límites fijos (100 cuentas y 500 movimientos aceptados).
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- Los datos incluidos son ficticios y no representan cuentas, clientes ni movimientos reales.

## Licencia

MIT. Consulta `../LICENSE`.
