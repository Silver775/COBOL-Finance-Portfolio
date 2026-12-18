# Casos de prueba — ECLPROV

Ejecuta `make test` desde el directorio `ECLPROV`. El script `tests/test_eclprov.sh` trabaja en un directorio temporal y no modifica `data/ecl_parameters.dat`, `data/loan_exposures.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

Parámetros: etapa `1` (`00050`/`00450`), etapa `2` (`00200`/`00600`) y etapa `3` (`01000`/`00800`).

| Préstamo | Días | Etapa | EAD | Colateral | No cubierta | ECL | Resultado |
|---|---:|---:|---:|---:|---:|---:|---|
| `LOAN-001` | 0 | 1 | 1000000 | 200000 | 800000 | 180 | Aceptado |
| `LOAN-002` | 15 | 2 | 2000000 | 500000 | 1500000 | 1800 | Aceptado |
| `LOAN-003` | 90 | 3 | 3000000 | 3500000 | 0 | 0 | Aceptado |
| `LOAN-004` | 45 | 2 | 1500000 | 0 | 1500000 | 1800 | Aceptado |
| `LOAN-005` | 30 | 2 | 1 | 0 | 1 | 0 | Aceptado |
| `LOAN-006` | — | — | 1000000 | — | — | — | Rechazado: `EXPECTED_5_FIELDS` |
| `LOAN-007` | 0 | — | 0 | 0 | — | — | Rechazado: `EAD_MUST_BE_POSITIVE` |
| `LOAN-008` | — | — | 1000000 | 0 | — | — | Rechazado: `EXPECTED_5_FIELDS` (campo extra) |

- Préstamos válidos: `5`; rechazados: `3`.
- Etapa 1: `1`; etapa 2: `3`; etapa 3: `1`.
- EAD total: `7500001` céntimos; exposición no cubierta total: `3800001` céntimos; provisión total: `3780` céntimos.
- Código de retorno de la ejecución: `4`.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 8 préstamos válidos y 17 rechazos en un mismo fichero | 8 válidos, 17 rechazos, RC `4` |
| Etapa 1 | `DAYS_PAST_DUE = 0000` | Etapa `1` con parámetros de etapa 1 |
| Límite inferior etapa 2 | `DAYS_PAST_DUE = 0001` | Etapa `2` |
| Límite superior etapa 2 | `DAYS_PAST_DUE = 0089` | Etapa `2` |
| Límite inferior etapa 3 | `DAYS_PAST_DUE = 0090` | Etapa `3` |
| Colateral superior a EAD | EAD 1000000, colateral 3500000 | Exposición no cubierta `0`, ECL `0` |
| Colateral cero | EAD sin colateral | Exposición no cubierta igual a EAD |
| Redondeo a cero | EAD de 1 céntimo | ECL `0` |
| Redondeo a 1 céntimo | EAD 1000 en etapa 2 | ECL `1` |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Campos ausentes | Cuatro campos | `EXPECTED_5_FIELDS` |
| Campos extra | Seis campos | `EXPECTED_5_FIELDS` |
| Identificador vacío | Primer campo vacío | `LOAN_ID_REQUIRED` |
| Identificador largo | 17 caracteres | `LOAN_ID_TOO_LONG` (ID truncado a 16 en el rechazo) |
| Identificador con espacios | `LOAN SPACE` | `LOAN_ID_CONTAINS_SPACES` |
| Cliente vacío | Segundo campo vacío | `CUSTOMER_ID_REQUIRED` |
| Cliente largo | 13 caracteres | `CUSTOMER_ID_TOO_LONG` |
| Cliente con espacios | `CUST D` | `CUSTOMER_ID_CONTAINS_SPACES` |
| Días vencidos con 3 dígitos | `000` | `DAYS_PAST_DUE_MUST_BE_4_DIGITS` |
| Días vencidos no numéricos | `00A0` | `DAYS_PAST_DUE_MUST_BE_4_DIGITS` |
| EAD corta | 11 dígitos | `EAD_MUST_BE_12_DIGITS` |
| EAD no numérica | Letra en la EAD | `EAD_MUST_BE_12_DIGITS` |
| EAD cero | `000000000000` | `EAD_MUST_BE_POSITIVE` |
| Colateral corto | 11 dígitos | `COLLATERAL_MUST_BE_12_DIGITS` |
| Colateral no numérico | Letra en el colateral | `COLLATERAL_MUST_BE_12_DIGITS` |
| Identificador duplicado | Repite `LOAN-001` | `DUPLICATE_LOAN_ID` |
| Lote solo válido | Dos préstamos válidos | RC `0`, sin rechazos |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Catálogo de parámetros ausente | No existe `data/ecl_parameters.dat` | RC `12` |
| Línea de parámetro inválida | PD de 4 dígitos | RC `12` |
| Etapa duplicada | Dos filas con etapa `1` | RC `12` |
| Etapa sin parámetro | Solo se carga etapa `1` y llega un préstamo en etapa 2 | `STAGE_NOT_CONFIGURED`, RC `4` |
| Fichero de préstamos ausente | No existe `data/loan_exposures.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |
| Capacidad de préstamos | 501 préstamos distintos | 500 válidos, `CAPACITY_EXCEEDED`, RC `8` |

## Comprobaciones manuales recomendadas

- Añadir préstamos con `DAYS_PAST_DUE` `0089` y `0090` para confirmar el cambio de etapa 2 a etapa 3.
- Modificar PD y LGD de una etapa y comprobar el efecto en `ECL_CENTS`.
- Añadir un préstamo con colateral igual a la EAD para confirmar exposición no cubierta `0`.
- Cargar solo algunas etapas para observar `STAGE_NOT_CONFIGURED`.
- Probar valores `10001` en PD o LGD y confirmar el código `12`.

Los datos, clientes y resultados de estas pruebas son ficticios y no constituyen una validación contable, bancaria ni de riesgo crediticio. El proyecto no se ha probado en IBM z/OS.
