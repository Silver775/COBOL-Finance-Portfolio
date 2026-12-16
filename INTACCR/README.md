# INTACCR

**[Read this documentation in English](README.en.md)**

**Devengo diario de intereses para cuentas de depósito y préstamo**

INTACCR calcula el interés acumulado de un lote de cuentas entre la última fecha de acumulación de cada cuenta y una fecha de proceso común. Trabaja con aritmética entera exacta en céntimos y puntos básicos, redondeo half-up y las convenciones de cómputo de días `ACT/360`, `ACT/365` y `30E/360`. Separa las cuentas válidas de las rechazadas con motivos de rechazo estables.

> Proyecto educativo de portfolio. No es un libro contable, no actualiza saldos y no se ha validado para banca de producción ni en IBM z/OS.

## Funcionalidad

- Lee la fecha de proceso (`YYYYMMDD`) de `data/process_date.dat`; si el fichero falta, está vacío o la fecha es inválida, la ejecución termina con código `12`.
- Exige exactamente seis campos delimitados por `|` por cada cuenta.
- Valida `ACCOUNT_ID` (1 a 16 caracteres, sin espacios), `PRODUCT` (`DEPOSIT` o `LOAN`, sin distinguir mayúsculas), un principal de 12 dígitos en céntimos mayor que cero, un tipo anual de 5 dígitos en puntos básicos (`00000` a `10000`), una convención de días admitida y una fecha de última acumulación real no posterior a la fecha de proceso.
- Calcula el periodo de devengo en días con `ACT/360`, `ACT/365` o `30E/360`; rechaza periodos superiores a 366 días.
- Redondea el interés half-up con aritmética entera exacta: sin coma flotante.
- Emite `PAYABLE` para depósitos y `RECEIVABLE` para préstamos.
- Rechaza los campos que superan su longitud máxima en lugar de truncarlos y aceptarlos.
- Comprueba el estado de fichero en apertura, lectura, escritura y cierre.
- Devuelve códigos de retorno diferenciados: `0`, `4` y `12`.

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

Con los datos de ejemplo incluidos (4 cuentas válidas y 1 rechazada), `./run.sh` termina con código de retorno `4` y un interés total acumulado de 22 596 céntimos.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno bancario de producción.

## Formato de entrada

### Fecha de proceso

`data/process_date.dat` contiene en su primera línea una fecha `YYYYMMDD` (las líneas adicionales se ignoran). Los espacios finales se recortan y el valor debe tener exactamente 8 caracteres. El año mínimo aceptado es 1601 y los años bisiestos siguen la regla gregoriana.

### Cuentas

`data/accrual_accounts.dat` es texto delimitado por `|` sin cabecera y con exactamente seis campos por línea:

```text
ACCOUNT_ID|PRODUCT|PRINCIPAL_CENTS|RATE_BPS|DAY_COUNT|LAST_ACCRUAL_DATE
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `ACCOUNT_ID` | 1 a 16 | Obligatorio, sin espacios interiores |
| `PRODUCT` | `DEPOSIT` o `LOAN` | Se normaliza a mayúsculas |
| `PRINCIPAL_CENTS` | Exactamente 12 dígitos | Mayor que cero; importe en céntimos |
| `RATE_BPS` | Exactamente 5 dígitos | Entre `00000` y `10000`; tipo anual en puntos básicos |
| `DAY_COUNT` | `ACT/360`, `ACT/365` o `30E/360` | Se normaliza a mayúsculas |
| `LAST_ACCRUAL_DATE` | Exactamente 8 dígitos `YYYYMMDD` | Fecha real, no posterior a la fecha de proceso |

Los registros de entrada se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios al principio y al final de cada campo se recortan antes de validar y de escribir la salida. En el fichero de rechazos, `ACCOUNT_ID` se muestra recortado y truncado a 16 caracteres cuando el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

## Cálculo del interés

- `PRINCIPAL_CENTS` está expresado en céntimos de euro.
- `RATE_BPS` es un tipo nominal anual en puntos básicos: `00350` equivale a 350 bps = 3,50 % anual.
- El interés se calcula con aritmética entera exacta y redondeo half-up (mitades hacia arriba):

```text
interest_cents = (principal_cents × rate_bps × days + denominator / 2) / denominator
```

donde la división es entera y `denominator = 10000 × base`, con `base = 365` para `ACT/365` y `base = 360` para `ACT/360` y `30E/360`. Al trabajar con valores no negativos, sumar `denominator / 2` antes de dividir implementa el redondeo half-up sin coma flotante.

### Convenciones de cómputo de días

| Convención | Cálculo de `days` | Base del denominador |
|---|---|---:|
| `ACT/360` | Días naturales reales entre la última fecha y la fecha de proceso | 360 |
| `ACT/365` | Días naturales reales entre ambas fechas (el año bisiesto no cambia la base) | 365 |
| `30E/360` | `360 × (Y2 − Y1) + 30 × (M2 − M1) + (D2′ − D1′)`, sustituyendo el día `31` por `30` en ambas fechas | 360 |

`30E/360` es la convención europea 30/360: solo ajusta el día 31 a 30 y no aplica los ajustes de fin de febrero de otras variantes (como 30E/360 ISDA). Por ejemplo, del `20261130` al `20261231` resultan 30 días porque el 31 de diciembre se trata como 30. Para `ACT/360` y `ACT/365` se usa la diferencia entre fechas reales (`FUNCTION INTEGER-OF-DATE`).

Antes de calcular los días se rechaza toda última fecha posterior a la fecha de proceso (`DATE_BEFORE_LAST_ACCRUAL`). Si el número de días resultante supera 366, la cuenta se rechaza con `ACCRUAL_PERIOD_TOO_LONG`; no se admiten periodos de más de un año. Para `30E/360` también se comprueba que la diferencia ajustada no sea negativa.

### Dirección contable y formato de salida

- `DEPOSIT` genera `DIRECTION = PAYABLE` (interés a pagar al depositante).
- `LOAN` genera `DIRECTION = RECEIVABLE` (interés a cobrar por la entidad).

`output/accrual_postings.dat` incluye cabecera y una línea por cuenta válida:

```text
ACCOUNT_ID|PRODUCT|PRINCIPAL_CENTS|RATE_BPS|DAY_COUNT|DAYS|INTEREST_CENTS|DIRECTION
```

`PRINCIPAL_CENTS` (12 dígitos), `RATE_BPS` (5 dígitos) e `INTEREST_CENTS` (14 dígitos) se escriben con ceros a la izquierda. `DAYS` se escribe sin ceros a la izquierda (`0`, `1`, `30`, etc.). `PRODUCT` y `DAY_COUNT` se emiten en mayúsculas. `output/rejected_accounts.dat` contiene `ACCOUNT_ID|REASON`.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_6_FIELDS`: número de separadores distinto de 5 o más de seis campos.
3. `ACCOUNT_ID_REQUIRED`, `ACCOUNT_ID_TOO_LONG`, `ACCOUNT_ID_CONTAINS_SPACES`.
4. `INVALID_PRODUCT`: producto distinto de `DEPOSIT` o `LOAN`.
5. `PRINCIPAL_MUST_BE_12_DIGITS`, `PRINCIPAL_MUST_BE_POSITIVE`.
6. `RATE_MUST_BE_5_DIGITS`, `RATE_OUT_OF_RANGE` (mayor que `10000`).
7. `INVALID_DAY_COUNT`.
8. `INVALID_LAST_ACCRUAL_DATE`.
9. `DATE_BEFORE_LAST_ACCRUAL`.
10. `ACCRUAL_PERIOD_TOO_LONG` (más de 366 días).

## Códigos de retorno

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin cuentas rechazadas |
| `4` | Lote procesado con una o más cuentas rechazadas |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros, o fecha de proceso ausente o inválida |

## Resultados con los datos de ejemplo

Con `data/process_date.dat = 20261231` y las cinco líneas de ejemplo, el programa escribe 4 postings (`DEP-2026-001` con 96 céntimos, `LOAN-2026-001` con 1667 céntimos, `DEP-2026-002` con 20833 céntimos en 30 días y `DEP-2026-003` con 0 céntimos), rechaza `BAD-2026-001|INVALID_DAY_COUNT`, informa de un total de 22 596 céntimos y termina con código `4`.

## Estructura

- `src/INTACCR.cbl`: programa COBOL.
- `data/process_date.dat`, `data/accrual_accounts.dat`: entradas ficticias de ejemplo.
- `output/`: destino de resultados.
- `tests/test_intaccr.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/intaccr-build.yml` instala GnuCOBOL en un runner Ubuntu, compila INTACCR, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`PROCDD`, `ACCDD`, `POSTDD`, `REJDD`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Solo se admiten los productos `DEPOSIT` y `LOAN` y las tres convenciones de días indicadas.
- No se implementan calendarios de festivos, capitalización compuesta, impuestos, retenciones, comisiones, actualización de saldos ni de fechas de acumulación.
- El interés se redondea una sola vez por cuenta y periodo; no se devenga día a día.
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- No hay persistencia, auditoría ni control de concurrencia; el programa procesa un único fichero secuencial de entrada y una única fecha de proceso.
- Los datos incluidos son ficticios y no representan cuentas, clientes ni operaciones reales.

## Licencia

MIT. Consulta `../LICENSE`.
