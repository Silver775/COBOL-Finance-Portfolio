# Casos de prueba — TAXWITH

Ejecuta `make test` desde el directorio `TAXWITH`. El script `tests/test_taxwith.sh` trabaja en un directorio temporal y no modifica `data/withholding_rates.dat`, `data/income_payments.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

| Pago | Resultado | Detalle |
|---|---|---|
| `PAY-2026-001` | Válido | Dividendo doméstico, tasa `01500`, retención `1500000`, neto `8500000` |
| `PAY-2026-002` | Válido | Interés no residente con tratado `01500`, retención `750000`, neto `4250000` |
| `PAY-2026-003` | Válido | Royalty no residente sin tratado, tasa `03000`, retención `600000`, neto `1400000` |
| `PAY-2026-004` | Válido | Dividendo doméstico de `30` céntimos, retención half-up `5`, neto `25` |
| `PAY-2026-005` | Rechazado | `TREATY_RATE_EXCEEDS_STATUTORY` (tratado `03500` frente a `03000`) |

- Total válidos: `4`; rechazados: `1`.
- Bruto total: `17000030` céntimos; retención total: `2850005`; neto total: `14150025`.
- Código de retorno de la ejecución: `4`.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 8 pagos válidos y 21 rechazos en un mismo fichero | 8 postings, 21 rechazos, RC `4` |
| Tasa estatutaria doméstica | Dividendo doméstico, bruto `10000000` | Tasa `01500`, retención `1500000` |
| Normalización | `interest` y `non_resident` en minúsculas | Se emiten `INTEREST` y `NON_RESIDENT` |
| Tratado no residente | Interés no residente con tratado `01500` | Tasa efectiva `01500`, retención `750000` |
| Tratado igual a estatutaria | Interés no residente con tratado `03000` | Aceptado, tasa efectiva `03000` |
| Sin tratado | Royalty no residente con `00000` | Tasa estatutaria `03000` |
| Redondeo half-up | Bruto `30`, tasa `01500` | Retención `5`, neto `25` |
| Redondeo hacia abajo | Bruto `1`, tasa `01500` | Retención `0`, neto `1` |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Campos ausentes | Cinco campos | `EXPECTED_6_FIELDS` |
| Campos extra | Siete campos | `EXPECTED_6_FIELDS` |
| Identificador vacío | Primer campo vacío | `PAYMENT_ID_REQUIRED` |
| Identificador largo | 17 caracteres | `PAYMENT_ID_TOO_LONG` (ID truncado a 16 en el rechazo) |
| Identificador con espacios | `PAY SPACE` | `PAYMENT_ID_CONTAINS_SPACES` |
| Beneficiario vacío | Segundo campo vacío | `PAYEE_ID_REQUIRED` |
| Beneficiario largo | 13 caracteres | `PAYEE_ID_TOO_LONG` |
| Beneficiario con espacios | `PAYEE ALPHA` | `PAYEE_ID_CONTAINS_SPACES` |
| Tipo de renta inválido | `BOND` | `INVALID_INCOME_TYPE` |
| Tipo de renta demasiado largo | 13 caracteres (`DIVIDENDEXTRA`) | `INVALID_INCOME_TYPE` |
| Bruto corto | 11 dígitos | `GROSS_MUST_BE_12_DIGITS` |
| Bruto no numérico | Letra en el bruto | `GROSS_MUST_BE_12_DIGITS` |
| Bruto cero | `000000000000` | `GROSS_MUST_BE_POSITIVE` |
| Residencia inválida | `FOREIGN` | `INVALID_RESIDENCY` |
| Tratado corto | 4 dígitos | `TREATY_RATE_MUST_BE_5_DIGITS` |
| Tratado no numérico | Letra en el tratado | `TREATY_RATE_MUST_BE_5_DIGITS` |
| Tratado fuera de rango | `10001` | `TREATY_RATE_OUT_OF_RANGE` |
| Tratado en pago doméstico | `DOMESTIC` con `00001` | `TREATY_NOT_APPLICABLE` |
| Tratado superior a estatutaria | Interés no residente con `03500` frente a `03000` | `TREATY_RATE_EXCEEDS_STATUTORY` |
| Identificador duplicado | Repite `PAY-A` | `DUPLICATE_PAYMENT_ID` |
| Combinación sin tasa | Tabla solo con `DIVIDEND|DOMESTIC`; pago `INTEREST|DOMESTIC` | `NO_RATE_CONFIGURED`, RC `4` |
| Línea vacía en tabla de tasas | Línea en blanco antes de una tasa válida | Se ignora y carga `1` tasa |
| Lote solo válido | Dos pagos válidos | RC `0`, sin rechazos |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Tabla de tasas ausente | No existe `data/withholding_rates.dat` | RC `12` |
| Tasa mal formada | `DIVIDEND|DOMESTIC|1500` (4 dígitos) | RC `12` |
| Tasa duplicada | Dos líneas `DIVIDEND|DOMESTIC` | RC `12` |
| Fichero de pagos ausente | No existe `data/income_payments.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |
| Capacidad de pagos aceptados | 501 identificadores distintos | 500 postings, `CAPACITY_EXCEEDED`, RC `8` |

## Comprobaciones manuales recomendadas

- Añadir espacios exteriores alrededor de los campos del pago y de la tasa para verificar el recorte previo a la validación.
- Cambiar la tasa de tratado de un no residente a `00000` y comparar con la tasa estatutaria.
- Modificar la tabla de tasas para dejar una combinación sin configurar y observar `NO_RATE_CONFIGURED`.
- Repetir con una línea de tasa con seis campos para confirmar el error fatal de carga.

Los datos, beneficiarios y resultados de estas pruebas son ficticios y no constituyen una validación fiscal, contable ni bancaria. El proyecto no se ha probado en IBM z/OS.
