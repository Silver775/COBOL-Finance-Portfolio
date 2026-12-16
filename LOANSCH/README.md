# LOANSCH

**[Read this documentation in English](README.en.md)**

**Generador de calendarios de amortización de préstamos**

LOANSCH genera calendarios de amortización de cuota constante (sistema francés) para un lote de préstamos. Calcula con aritmética entera exacta en céntimos la cuota mensual mínima que devuelve el principal dentro del plazo solicitado, emite una fila por cuota y un resumen por préstamo, y separa las solicitudes rechazadas con motivos estables.

> Proyecto educativo de portfolio. No es un sistema de concesión de préstamos ni asesoramiento financiero, usa tipos nominales anuales divididos entre 12 con redondeo entero al céntimo y no se ha validado para banca de producción ni en IBM z/OS.

## Funcionalidad

- Exige exactamente cuatro campos delimitados por `|` por solicitud.
- Valida `LOAN_ID` (1 a 20 caracteres, sin espacios), un principal de 12 dígitos en céntimos mayor que cero, un tipo anual de 5 dígitos en puntos básicos (`00000` a `10000`) y un plazo de 3 dígitos entre `001` y `360` meses.
- Calcula el interés mensual con aritmética entera exacta y redondeo half-up: `(saldo × rate_bps + 60000) / 120000`.
- Encuentra la cuota mensual mínima en céntimos enteros mediante búsqueda binaria sobre la simulación entera, sin coma flotante.
- Ajusta la última cuota al saldo pendiente y detiene el calendario cuando el saldo llega a cero.
- Emite calendarios, resúmenes y rechazos con códigos de retorno diferenciados `0`, `4` y `12`.
- Comprueba el estado de fichero en apertura, lectura, escritura y cierre.
- Rechaza los identificadores que superan la longitud máxima en lugar de truncarlos y aceptarlos.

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

Con los datos de ejemplo incluidos (3 préstamos válidos y 1 solicitud rechazada), `./run.sh` termina con código de retorno `4`.

Verificación local: compilación sin avisos y pruebas de integración superadas con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2). El workflow de CI está preparado para Ubuntu; no se ha probado en z/OS ni en un entorno bancario de producción.

## Formato de entrada

`data/loan_requests.dat` es texto delimitado por `|` sin cabecera y con exactamente cuatro campos por línea:

```text
LOAN_ID|PRINCIPAL_CENTS|ANNUAL_RATE_BPS|TERM_MONTHS
```

| Campo | Longitud / formato | Regla |
|---|---|---|
| `LOAN_ID` | 1 a 20 | Obligatorio, sin espacios interiores |
| `PRINCIPAL_CENTS` | Exactamente 12 dígitos | Mayor que cero; principal en céntimos |
| `ANNUAL_RATE_BPS` | Exactamente 5 dígitos | Entre `00000` y `10000`; tipo nominal anual en puntos básicos |
| `TERM_MONTHS` | Exactamente 3 dígitos | Entre `001` y `360` meses |

Los registros de entrada se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios al principio y al final de cada campo se recortan antes de validar y de escribir la salida. En el fichero de rechazos, `LOAN_ID` se muestra recortado y truncado a 20 caracteres cuando el valor original era más largo.

## Cálculo de la amortización

### Interés mensual

El tipo anual en puntos básicos se convierte en tipo mensual nominal dividiendo entre 12 y entre 10 000. El interés de cada mes se calcula sobre el saldo vivo al inicio del mes con aritmética entera y redondeo half-up:

```text
interest_cents = (balance_cents × annual_rate_bps + 60000) / 120000
```

La división es entera (truncamiento hacia abajo con valores no negativos). El término `+ 60000` equivale a sumar la mitad del denominador `120000` para redondear las mitades hacia arriba, ya que `monthly_rate = rate_bps / 120000`.

### Búsqueda de la cuota mínima

No se usa coma flotante ni la fórmula cerrada de anualidades. La cuota mensual `K` se define como el menor entero de céntimos que amortiza el principal en un máximo de `N = TERM_MONTHS` meses. La búsqueda binaria recorre el rango `[0, 2 × principal + 1]`:

- Cota inferior `0`: no puede liquidar un principal positivo.
- Cota superior `2 × principal + 1`: con un tipo anual máximo del 100 % (`10000` bps), el interés del primer mes no supera el principal, por lo que esta cuota liquida en el primer mes.

Para cada cuota candidata se simulan hasta `N` meses:

1. Se calcula el interés mensual sobre el saldo.
2. Si la cuota es menor o igual que el interés, el saldo nunca baja y la cuota se descarta.
3. Si la cuota es mayor o igual que saldo más interés, el préstamo queda liquidado ese mes y la cuota se acepta.
4. En otro caso, el saldo se reduce en `cuota − interés` y se pasa al mes siguiente.

La simulación es monótona (si una cuota liquida, cualquier cuota mayor también lo hace), de modo que la búsqueda binaria encuentra la cuota mínima exacta.

### Calendario y última cuota

Generado el calendario con la cuota regular `K`, en cada mes:

- Si `K` cubre el saldo más el interés, el pago de ese mes es `saldo + interés` (última cuota, menor o igual que `K`) y el saldo queda en cero.
- En caso contrario, el pago es `K`, el principal amortizado es `K − interés` y el saldo se reduce en esa cantidad.

El calendario termina cuando el saldo llega a cero o al agotar `N` meses. La cuota mínima entera puede liquidar antes del plazo solicitado por efecto del redondeo al céntimo; por ejemplo, con principal `5` céntimos, tipo `0` y plazo `4` meses, la cuota mínima es `2` céntimos y el préstamo se liquida en 3 meses (`2`, `2`, `1`). En ese caso `MONTHS_TO_PAYOFF` es `3`, `FINAL_PAYMENT_CENTS` es `1` y el calendario solo contiene 3 filas. El sistema francés clásico usaría una cuota fraccionaria; aquí se trabaja siempre con céntimos enteros.

### Ejemplo de cálculo

Para `LOAN-2026-001` (principal `10000000` céntimos, tipo `00650` bps, plazo `012` meses):

- Interés del mes 1: `(10000000 × 650 + 60000) / 120000 = 54167` céntimos.
- Cuota mínima: `862965` céntimos.
- Principal amortizado en el mes 1: `862965 − 54167 = 808798`; saldo: `9191202`.
- Última cuota (mes 12): `862955`; interés total: `355570`; total pagado: `10355570`.

## Ficheros de salida

`output/loan_schedules.dat` contiene cabecera y una fila por cuota:

```text
LOAN_ID|INSTALLMENT_NO|PAYMENT_CENTS|INTEREST_CENTS|PRINCIPAL_CENTS|BALANCE_CENTS
```

`INSTALLMENT_NO` tiene 3 dígitos con ceros a la izquierda; los cuatro importes tienen 14 dígitos con ceros a la izquierda. `BALANCE_CENTS` es el saldo después del pago.

`output/loan_summary.dat` contiene cabecera y una fila por préstamo válido:

```text
LOAN_ID|PRINCIPAL_CENTS|RATE_BPS|TERM_MONTHS|MONTHLY_PAYMENT_CENTS|FINAL_PAYMENT_CENTS|MONTHS_TO_PAYOFF|TOTAL_INTEREST_CENTS|TOTAL_PAID_CENTS
```

`PRINCIPAL_CENTS` tiene 12 dígitos, `RATE_BPS` 5, `TERM_MONTHS` y `MONTHS_TO_PAYOFF` 3, y los importes de cuota y totales 14 dígitos con ceros a la izquierda. `MONTHLY_PAYMENT_CENTS` es la cuota regular `K`; `FINAL_PAYMENT_CENTS` es el importe de la última fila del calendario.

`output/rejected_loans.dat` contiene `LOAN_ID|REASON`.

## Motivos de rechazo

El orden de validación determina el primer motivo informado:

1. `EMPTY_RECORD`: línea vacía.
2. `EXPECTED_4_FIELDS`: número de separadores distinto de 3 o más de cuatro campos.
3. `LOAN_ID_REQUIRED`, `LOAN_ID_TOO_LONG`, `LOAN_ID_CONTAINS_SPACES`.
4. `PRINCIPAL_MUST_BE_12_DIGITS`, `PRINCIPAL_MUST_BE_POSITIVE`.
5. `RATE_MUST_BE_5_DIGITS`, `RATE_OUT_OF_RANGE` (mayor que `10000`).
6. `TERM_MUST_BE_3_DIGITS`, `TERM_OUT_OF_RANGE` (fuera de `001`–`360`).

## Códigos de retorno

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin préstamos rechazados |
| `4` | Lote procesado con uno o más préstamos rechazados |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros |

## Resultados con los datos de ejemplo

El fichero de ejemplo contiene tres préstamos válidos y una solicitud rechazada (`LOAN-BAD-001|TERM_OUT_OF_RANGE`). Se generan 16 filas de calendario (12 + 3 + 1) más cabeceras, 3 filas de resumen y 1 rechazo; el código de retorno es `4`.

## Estructura

- `src/LOANSCH.cbl`: programa COBOL.
- `data/loan_requests.dat`: lote ficticio de ejemplo.
- `output/`: destino de resultados.
- `tests/test_loansch.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios de prueba.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/loansch-build.yml` instala GnuCOBOL en un runner Ubuntu, compila LOANSCH, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`LOANIN`, `SCHEDOUT`, `SUMOUT`, `REJOUT`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Usa tipo nominal anual dividido entre 12 con redondeo entero al céntimo; no modela TAE, comisiones, seguros, carencias ni tipos variables.
- No genera fechas reales de vencimiento: las cuotas se numeran de `001` a `N`.
- El plazo está limitado a 1–360 meses y el principal a 12 dígitos en céntimos.
- La última cuota puede ser inferior a la cuota regular y el redondeo al céntimo puede provocar liquidación anticipada (reflejada en el resumen).
- Las entradas se leen en registros de 512 caracteres; las líneas más largas pueden quedar truncadas por el runtime.
- No hay persistencia, auditoría ni control de concurrencia; el programa procesa un único fichero secuencial de entrada.
- Los datos incluidos son ficticios y no representan préstamos, clientes ni contratos reales.

## Licencia

MIT. Consulta `../LICENSE`.
