# Casos de prueba — STLMTNET

Ejecuta `make test` desde el directorio `STLMTNET`. El script `tests/test_stlmtnet.sh` trabaja en un directorio temporal y no modifica `data/obligations.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

| Posición | Lado `RECEIVE` | Lado `PAY` | Neto | Obligaciones |
|---|---:|---:|---|---:|
| `CP-ALPHA|EUR` | 15 000 000 | 5 000 000 | `RECEIVE` 10 000 000 | 2 |
| `CP-ALPHA|USD` | 0 | 3 000 000 | `PAY` 3 000 000 | 1 |
| `CP-BETA|EUR` | 2 000 000 | 2 000 000 | `FLAT` 0 | 2 |
| `CP-GAMMA|GBP` | 1 250 000 | 1 000 000 | `RECEIVE` 250 000 | 2 |

- Total válidas: `7`; rechazadas: `1`.
- Rechazo: `OBL-2026-008|AMOUNT_MUST_BE_POSITIVE`.
- Código de retorno de la ejecución: `4`.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 7 obligaciones válidas y 16 rechazos en un mismo fichero | 4 posiciones, 16 rechazos, RC `4` |
| Normalización | Divisa `eur` y dirección `receive` en minúsculas | Se emiten `EUR` y `RECEIVE` |
| Neto `RECEIVE` | Lado cobro mayor que lado pago | `NET_DIRECTION=RECEIVE`, diferencia positiva |
| Neto `PAY` | Solo obligaciones `PAY` | `NET_DIRECTION=PAY`, importe pagadero |
| Neto `FLAT` | Lados `RECEIVE` y `PAY` iguales | `NET_DIRECTION=FLAT`, `NET_CENTS=0` |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Campos ausentes | Cuatro campos | `EXPECTED_5_FIELDS` |
| Campos extra | Seis campos | `EXPECTED_5_FIELDS` |
| Identificador vacío | Primer campo vacío | `OBLIGATION_ID_REQUIRED` |
| Identificador largo | 17 caracteres | `OBLIGATION_ID_TOO_LONG` (ID truncado a 16 en el rechazo) |
| Identificador con espacios | `OBL SPACE` | `OBLIGATION_ID_CONTAINS_SPACES` |
| Contraparte vacía | Segundo campo vacío | `COUNTERPARTY_ID_REQUIRED` |
| Contraparte larga | 13 caracteres | `COUNTERPARTY_ID_TOO_LONG` |
| Contraparte con espacios | `CP ALPHA` | `COUNTERPARTY_ID_CONTAINS_SPACES` |
| Divisa corta | `EU` | `INVALID_CURRENCY` |
| Divisa no alfabética | `E1R` | `INVALID_CURRENCY` |
| Dirección inválida | `SEND` | `INVALID_DIRECTION` |
| Importe corto | 11 dígitos | `AMOUNT_MUST_BE_12_DIGITS` |
| Importe no numérico | Letra en el importe | `AMOUNT_MUST_BE_12_DIGITS` |
| Importe cero | `000000000000` | `AMOUNT_MUST_BE_POSITIVE` |
| Identificador duplicado | Repite `OBL-A` | `DUPLICATE_OBLIGATION_ID` |
| Lote solo válido | Dos obligaciones de la misma pareja | RC `0`, sin rechazos |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Entrada ausente | No existe `data/obligations.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |
| Capacidad de posiciones | 101 parejas contraparte/divisa distintas | 100 posiciones, `CAPACITY_EXCEEDED`, RC `8` |

## Comprobaciones manuales recomendadas

- Cambiar mayúsculas y minúsculas en la divisa y la dirección para observar la normalización.
- Repetir con dos divisas distintas para la misma contraparte y confirmar que no se compensan.
- Revisar el orden de salida de las posiciones cuando la primera obligación de una pareja aparece más tarde en el fichero.
- Añadir espacios exteriores alrededor de los campos para comprobar el recorte previo a la validación.

Los datos, contrapartes y resultados de estas pruebas son ficticios y no constituyen una validación bancaria ni de pagos. El proyecto no se ha probado en IBM z/OS.
