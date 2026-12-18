# Casos de prueba — CASHFLOW

Ejecuta `make test` desde el directorio `CASHFLOW`. El script `tests/test_cashflow.sh` trabaja en un directorio temporal y no modifica `data/process_date.dat`, `data/opening_balances.dat`, `data/cash_items.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

Fecha de proceso: `20261231`. Saldos iniciales: `ACC-001|EUR|1000000`, `ACC-002|USD|500000`, `ACC-003|EUR|100000`.

| Movimiento | Cuenta | Fecha valor | Dirección | Importe | Saldo tras movimiento | Estado | Resultado |
|---|---|---|---|---:|---:|---|---|
| `CF-001` | `ACC-001` | 20270105 | `IN` | 250000 | 1250000 | `OK` | Aceptado |
| `CF-002` | `ACC-001` | 20270110 | `OUT` | 500000 | 750000 | `OK` | Aceptado |
| `CF-003` | `ACC-001` | 20270115 | `OUT` | 1000000 | 250000 | `OVERDRAFT` | Aceptado (saldo real −250000) |
| `CF-004` | `ACC-002` | 20270120 | `IN` | 100000 | 600000 | `OK` | Aceptado |
| `CF-005` | `ACC-002` | 20270125 | `OUT` | 700000 | 100000 | `OVERDRAFT` | Aceptado (saldo real −100000) |
| `CF-006` | `ACC-003` | 20270101 | `IN` | 1 | 100001 | `OK` | Aceptado |
| `CF-007` | `ACC-999` | 20270101 | `IN` | 100 | — | — | Rechazado: `ACCOUNT_NOT_FOUND` |
| `CF-008` | `ACC-001` | 20270101 | `IN` | 100 | — | — | Rechazado: `CURRENCY_MISMATCH` (USD en cuenta EUR) |
| `CF-009` | `ACC-003` | 20261231 | `OUT` | 50 | 99951 | `OK` | Aceptado (fecha igual a proceso) |
| `CF-010` | `ACC-001` | 20261230 | `IN` | 100 | — | — | Rechazado: `VALUE_DATE_BEFORE_PROCESS` |
| `CF-011` | `ACC-001` | 20260230 | `IN` | 100 | — | — | Rechazado: `INVALID_VALUE_DATE` |
| `CF-012` | `ACC-001` | 20270101 | `SIDEWAYS` | 100 | — | — | Rechazado: `INVALID_DIRECTION` |
| `CF-013` | `ACC-001` | 20270101 | `IN` | 0 | — | — | Rechazado: `AMOUNT_MUST_BE_POSITIVE` |
| `CF-001` | `ACC-001` | 20270105 | `IN` | 100 | — | — | Rechazado: `DUPLICATE_ITEM_ID` |

- Movimientos válidos: `7`; rechazados: `7`.
- Entradas totales: `350001` céntimos; salidas totales: `2200050` céntimos.
- Cuentas en descubierto: `2` (`ACC-001` y `ACC-002`).
- Código de retorno de la ejecución: `4`.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 7 movimientos válidos y 7 rechazos | 7 válidos, 7 rechazos, RC `4` |
| Acumulación de saldo | Varios movimientos sobre la misma cuenta | Saldo encadenado en orden de fichero |
| Descubierto y valor absoluto | Saldo negativo tras un movimiento | `OVERDRAFT` y valor absoluto en la columna de saldo |
| Normalización de campos | Espacios exteriores, divisa y dirección en minúsculas | Valores recortados y convertidos a mayúsculas; movimiento aceptado |
| Fecha valor igual a proceso | `VALUE_DATE` igual a la fecha de proceso | Movimiento aceptado |
| Año bisiesto | Proceso `20240229`; fechas `20240229` y `20240301` | Movimientos aceptados, RC `0` |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Campos ausentes | Cinco campos | `EXPECTED_6_FIELDS` |
| Campos extra | Siete campos | `EXPECTED_6_FIELDS` |
| Identificador vacío | Primer campo vacío | `ITEM_ID_REQUIRED` |
| Identificador largo | 17 caracteres | `ITEM_ID_TOO_LONG` (ID truncado a 16 en el rechazo) |
| Identificador con espacios | `ID SPACE` | `ITEM_ID_CONTAINS_SPACES` |
| Cuenta vacía | Segundo campo vacío | `ACCOUNT_ID_REQUIRED` |
| Cuenta larga | 17 caracteres | `ACCOUNT_ID_TOO_LONG` |
| Cuenta con espacios | `ACC 001` | `ACCOUNT_ID_CONTAINS_SPACES` |
| Divisa corta | `EU` | `INVALID_CURRENCY` |
| Divisa no alfabética | `E1R` | `INVALID_CURRENCY` |
| Fecha inexistente | `20260230` | `INVALID_VALUE_DATE` |
| Fecha corta | 7 dígitos | `INVALID_VALUE_DATE` |
| Fecha anterior a proceso | `20261230` con proceso `20261231` | `VALUE_DATE_BEFORE_PROCESS` |
| Dirección inválida | `SIDEWAYS` | `INVALID_DIRECTION` |
| Dirección no permitida | `INX` | `INVALID_DIRECTION` |
| Importe corto | 11 dígitos | `AMOUNT_MUST_BE_12_DIGITS` |
| Importe no numérico | Letra en el importe | `AMOUNT_MUST_BE_12_DIGITS` |
| Importe cero | `000000000000` | `AMOUNT_MUST_BE_POSITIVE` |
| Cuenta inexistente | `ACC-999` | `ACCOUNT_NOT_FOUND` |
| Divisa distinta | Divisa del movimiento distinta de la cuenta | `CURRENCY_MISMATCH` |
| Identificador duplicado | Repite `NORM-001` | `DUPLICATE_ITEM_ID` |
| Lote solo válido | Dos movimientos válidos | RC `0`, sin rechazos |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Fecha de proceso ausente | No existe `data/process_date.dat` | RC `12` |
| Fecha de proceso inválida | `20260230` | RC `12` |
| Fecha de proceso vacía | Fichero de 0 bytes | RC `12` |
| Saldos iniciales ausentes | No existe `data/opening_balances.dat` | RC `12` |
| Línea inicial inválida | Divisa de 2 letras | RC `12` |
| Cuenta inicial duplicada | Dos líneas con `ACC-001` | RC `12` |
| Demasiadas cuentas iniciales | 101 cuentas | RC `12` |
| Fichero de movimientos ausente | No existe `data/cash_items.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |
| Capacidad de movimientos | 501 movimientos distintos | 500 válidos, `CAPACITY_EXCEEDED`, RC `8` |

## Comprobaciones manuales recomendadas

- Reordenar movimientos de una misma cuenta para verificar que el saldo sigue el orden del fichero y no la fecha valor.
- Añadir una entrada posterior a un descubierto para confirmar que el estado puntual vuelve a `OK` mientras la cuenta sigue contada como en descubierto en el resumen.
- Probar fechas de proceso y valor en años bisiestos y con el 29 de febrero.
- Revisar el recorte de espacios exteriores y la normalización a mayúsculas de divisa y dirección.

Los datos, cuentas y resultados de estas pruebas son ficticios y no constituyen una validación contable, bancaria ni de liquidez. El proyecto no se ha probado en IBM z/OS.
