# Casos de prueba — FEEBILL

Ejecuta `make test` desde el directorio `FEEBILL`. El script `tests/test_feebill.sh` trabaja en un directorio temporal y no modifica `data/fee_plans.dat`, `data/accounts.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

Planes: `BASIC`, `PREMIUM` y `SIMPLE`.

| Cuenta | Plan | Saldo medio | Transacciones | Base | Uso | Total | Exención | Resultado |
|---|---|---:|---:|---:|---:|---:|---|---|
| `ACC-001` | `BASIC` | 250000 | 8 | 1000 | 150 | 0 | `MIN_BALANCE` | Aceptada |
| `ACC-002` | `PREMIUM` | 100000 | 25 | 2500 | 125 | 2625 | `NONE` | Aceptada |
| `ACC-003` | `SIMPLE` | 60000 | 10 | 500 | 700 | 1200 | `NONE` | Aceptada |
| `ACC-004` | `BASIC` | 0 | 100 | 1000 | 4750 | 5000 | `NONE` | Aceptada (tope) |
| `ACC-005` | `BASIC` | 300000 | 1 | — | — | — | — | Rechazada: `ACCOUNT_INACTIVE` |
| `ACC-006` | `UNKNOWN` | 300000 | 1 | — | — | — | — | Rechazada: `PLAN_NOT_FOUND` |
| `ACC-007` | `PREMIUM` | 600000 | 21 | 2500 | 25 | 0 | `MIN_BALANCE` | Aceptada |
| `ACC-008` | `SIMPLE` | 10000 | 3 | 500 | 0 | 500 | `NONE` | Aceptada |

- Cuentas válidas: `6`; rechazadas: `2`; exentas: `2`.
- Base total: `8000` céntimos; uso total: `5750` céntimos; facturado total: `9325` céntimos.
- Código de retorno de la ejecución: `4`.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 7 cuentas válidas y 17 rechazos en un mismo fichero | 7 válidas, 17 rechazos, RC `4` |
| Exención por saldo | Saldo medio igual o superior al mínimo del plan | Total `0` y `WAIVER=MIN_BALANCE` |
| Sin exención | Saldo medio inferior al mínimo | `WAIVER=NONE` con total calculado |
| Tope máximo | Base más uso supera `CAP_CENTS` | Total igual al tope; base y uso conservan sus importes |
| Sin exceso de transacciones | `TXN_COUNT` igual a `INCLUDED_TXNS` | Uso `0` |
| Normalización de estado | Estado en minúsculas y campos con espacios exteriores | Cuenta aceptada y valores recortados |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Campos extra | Siete campos | `EXPECTED_6_FIELDS` |
| Identificador vacío | Primer campo vacío | `ACCOUNT_ID_REQUIRED` |
| Identificador largo | 17 caracteres | `ACCOUNT_ID_TOO_LONG` (ID truncado a 16 en el rechazo) |
| Identificador con espacios | `ACC SPACE` | `ACCOUNT_ID_CONTAINS_SPACES` |
| Cliente vacío | Segundo campo vacío | `CUSTOMER_ID_REQUIRED` |
| Cliente largo | 13 caracteres | `CUSTOMER_ID_TOO_LONG` |
| Cliente con espacios | `CUST D` | `CUSTOMER_ID_CONTAINS_SPACES` |
| Plan vacío | Tercer campo vacío | `PLAN_ID_REQUIRED` |
| Plan largo | 11 caracteres | `PLAN_ID_TOO_LONG` |
| Plan con espacios | `PLAN X` | `PLAN_ID_CONTAINS_SPACES` |
| Saldo corto | 11 dígitos | `AVG_BALANCE_MUST_BE_12_DIGITS` |
| Transacciones cortas | 3 dígitos | `TXN_COUNT_MUST_BE_4_DIGITS` |
| Estado inválido | `PAUSED` | `INVALID_STATUS` |
| Plan inexistente | Plan no cargado | `PLAN_NOT_FOUND` |
| Cuenta inactiva | Estado `INACTIVE` | `ACCOUNT_INACTIVE` |
| Identificador duplicado | Repite `ACC-A1` | `DUPLICATE_ACCOUNT_ID` |
| Lote solo válido | Dos cuentas válidas | RC `0`, sin rechazos |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Catálogo ausente | No existe `data/fee_plans.dat` | RC `12` |
| Línea de plan inválida | Cuota por transacción de 7 dígitos | RC `12` |
| Plan duplicado | Dos líneas con el mismo `PLAN_ID` | RC `12` |
| Demasiados planes | 21 planes distintos | RC `12` |
| Fichero de cuentas ausente | No existe `data/accounts.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |
| Capacidad de cuentas | 501 cuentas distintas | 500 válidas, `CAPACITY_EXCEEDED`, RC `8` |

## Comprobaciones manuales recomendadas

- Modificar `TXN_FEE_CENTS` y `CAP_CENTS` de un plan para observar el orden «tope y después exención».
- Añadir una cuenta con `AVG_BALANCE_CENTS` exactamente igual a `MIN_BALANCE_CENTS` para confirmar la exención por igualdad.
- Revisar el recorte de espacios exteriores y la normalización a mayúsculas del estado.
- Repetir con más de 20 planes y con un plan duplicado para confirmar el código `12`.

Los datos, clientes y resultados de estas pruebas son ficticios y no constituyen una validación contable, bancaria ni tarifaria. El proyecto no se ha probado en IBM z/OS.
