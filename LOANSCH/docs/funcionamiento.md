# LOANSCH — funcionamiento

## Objetivo y alcance

LOANSCH es un prototipo batch que genera el calendario de amortización de un lote de préstamos con cuota constante (sistema francés o de anualidades). Para cada préstamo válido calcula la cuota mensual entera mínima que liquida el principal dentro del plazo solicitado, genera una fila por mes con interés, principal y saldo pendiente, y resume los totales. Los préstamos inválidos se escriben en un fichero de rechazos. No valida solvencia, no firmado contratos ni genera fechas de vencimiento. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Abre `data/loan_requests.dat` para lectura y `output/loan_schedules.dat`, `output/loan_summary.dat` y `output/rejected_loans.dat` para escritura, comprobando `FILE STATUS`.
2. Escribe las cabeceras de los tres ficheros de salida.
3. Lee cada línea y comprueba que no está vacía y que contiene exactamente cuatro campos delimitados por `|`.
4. Valida identificador, principal, tipo y plazo en el orden indicado más abajo; el primer motivo aplicable es el que se informa.
5. Si el préstamo es válido, busca la cuota mensual mínima mediante búsqueda binaria, genera el calendario, calcula los totales y escribe el resumen.
6. Si el préstamo es rechazado, escribe `LOAN_ID|REASON` en `rejected_loans.dat`.
7. Cierra los ficheros, comprueba el estado de cierre y muestra un resumen de contadores.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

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

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `LOAN_ID` se muestra recortado y truncado a 20 caracteres si el valor original era más largo.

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

- `0`: lote procesado sin préstamos rechazados.
- `4`: lote procesado con uno o más préstamos rechazados.
- `12`: error de apertura, lectura, escritura o cierre de ficheros.

## Consideraciones y límites

El modelo usa tipo nominal anual dividido entre 12, sin capitalización efectiva (TAE), comisiones, seguros, carencias, periodos variables ni fechas reales de vencimiento. No contempla amortizaciones anticipadas fuera del calendario ni redondeos por cuota distintos del descrito. El rango de plazo es de 1 a 360 meses y el principal máximo es el de 12 dígitos en céntimos. Los cálculos intermedios usan enteros de 64 bits (`COMP-5`); un cambio de plataforma debe revisar tamaños y rangos.

No hay persistencia, auditoría ni control de concurrencia. Antes de un uso real habría que validar el modelo financiero con negocio y cumplimiento, añadir fechas y trazabilidad, y probar en la plataforma objetivo. Este proyecto es una demostración educativa y no se ha validado en IBM z/OS ni en un entorno bancario de producción.
