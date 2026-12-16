# INTACCR — funcionamiento

## Objetivo y alcance

INTACCR es un prototipo batch que calcula el devengo diario de intereses de un lote de cuentas de depósito y préstamo entre la última fecha de acumulación de cada cuenta y una fecha de proceso común. Genera un fichero de postings de intereses válidos y otro de cuentas rechazadas con su motivo. No mueve dinero, no actualiza saldos ni se conecta con un core bancario. Los datos de ejemplo son ficticios.

## Flujo de proceso

1. Lee la primera línea de `data/process_date.dat` y valida que sea una fecha `YYYYMMDD` real. Si el fichero falta, está vacío, la línea no tiene 8 caracteres o la fecha no existe, se detiene la ejecución con código de retorno `12`.
2. Abre `data/accrual_accounts.dat` para lectura y `output/accrual_postings.dat` y `output/rejected_accounts.dat` para escritura, comprobando `FILE STATUS`.
3. Escribe las cabeceras de ambos ficheros de salida.
4. Lee cada línea de cuentas y comprueba que no está vacía y que contiene exactamente seis campos delimitados por `|`.
5. Valida los campos en el orden descrito más abajo. El primer motivo aplicable es el que se informa.
6. Si la cuenta es válida, calcula los días y el interés, acumula el total y escribe el posting normalizado.
7. Si la cuenta es rechazada, escribe `ACCOUNT_ID|REASON` en `rejected_accounts.dat`.
8. Cierra los ficheros, comprueba el estado de cierre y muestra un resumen con los contadores y el interés total.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

## Formato de entrada

### Fecha de proceso

`data/process_date.dat` contiene en su primera línea una fecha `YYYYMMDD` (ocho dígitos). Se ignoran las líneas posteriores. Los espacios exteriores se recortan antes de validar; la longitud debe ser exactamente 8 tras recortar los espacios finales. El año mínimo aceptado es `1601` y se tienen en cuenta los años bisiestos (divisibles por 4, salvo los divisibles por 100 que no lo sean por 400).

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

Los registros se leen en campos de 512 caracteres; una línea más larga puede quedar truncada por el runtime de GnuCOBOL y no debe usarse como entrada válida. Los espacios exteriores de cada campo se recortan antes de validar y de escribir. En el fichero de rechazos, `ACCOUNT_ID` se muestra recortado y truncado a 16 caracteres si el valor original era más largo, para conservar la trazabilidad sin romper las columnas.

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

`30E/360` es la convención europea 30/360: solo ajusta el día 31 a 30 y no aplica ajustes de fin de febrero de otras variantes (como 30E/360 ISDA). Por ejemplo, del `20261130` al `20261231` resultan 30 días porque el 31 de diciembre se trata como 30. Para `ACT/360` y `ACT/365` se usa la diferencia entre fechas reales (`FUNCTION INTEGER-OF-DATE`).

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

- `0`: lote procesado sin cuentas rechazadas.
- `4`: lote procesado con una o más cuentas rechazadas.
- `12`: error de apertura, lectura, escritura o cierre de ficheros, o fecha de proceso ausente o inválida.

## Correspondencia con los datos de ejemplo

Con `data/process_date.dat = 20261231` y las cinco líneas de ejemplo se generan 4 postings (`DEP-2026-001` con 96 céntimos, `LOAN-2026-001` con 1667, `DEP-2026-002` con 20833 en 30 días y `DEP-2026-003` con 0), un rechazo `BAD-2026-001|INVALID_DAY_COUNT` y un total de 22596 céntimos. La ejecución termina con código `4`.

## Consideraciones y límites

El programa no aplica calendarios de festivos, no calcula intereses compuestos, no contempla retenciones, impuestos ni comisiones, y no actualiza saldos ni fechas de acumulación. Solo admite un lote secuencial con una única fecha de proceso y tres convenciones de días. El interés se redondea una sola vez por cuenta y periodo; no se reparte por día. Los límites de 366 días y 16 caracteres para el identificador son deliberadamente simples. No hay persistencia, auditoría ni control de concurrencia.

Antes de un uso real habría que ampliar el modelo de datos, parametrizar convenciones y límites, añadir trazabilidad, tratamiento centralizado de errores y pruebas de integración con los sistemas de la entidad. Este proyecto es una demostración educativa y no se ha validado en IBM z/OS ni en un entorno bancario de producción.
