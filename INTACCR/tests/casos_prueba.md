# Casos de prueba — INTACCR

Ejecuta `make test` desde el directorio `INTACCR`. El script `tests/test_intaccr.sh` trabaja en un directorio temporal y no modifica `data/process_date.dat`, `data/accrual_accounts.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

Fecha de proceso: `20261231`.

| Cuenta | Resultado | Detalle |
|---|---|---|
| `DEP-2026-001` | Válida | `ACT/365`, 1 día, interés `96` céntimos, `PAYABLE` |
| `LOAN-2026-001` | Válida | `ACT/360`, 1 día, interés `1667` céntimos, `RECEIVABLE` |
| `DEP-2026-002` | Válida | `30E/360`, 30 días, interés `20833` céntimos, `PAYABLE` |
| `DEP-2026-003` | Válida | Tipo `00000`, 1 día, interés `0`, `PAYABLE` |
| `BAD-2026-001` | Rechazada | `INVALID_DAY_COUNT` (`ACT/364`) |

- Total válidas: `4`; rechazadas: `1`.
- Interés total acumulado: `22596` céntimos.
- Código de retorno de la ejecución: `4`.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 5 cuentas válidas y 17 rechazos en un mismo fichero | `5` postings, `17` rechazos, total `22596` céntimos, RC `4` |
| `ACT/365` | `1000000` céntimos, `00350` bps, 1 día | Interés `96`, `PAYABLE` |
| `ACT/360` | `10000000` céntimos, `00600` bps, 1 día | Interés `1667`, `RECEIVABLE` |
| `30E/360` | Última fecha `20261130`, proceso `20261231` | `30` días, interés `20833` |
| Tipo cero | `00000` bps | Interés `0`, cuenta válida |
| Mismo día | Última fecha igual a la fecha de proceso | `0` días, interés `0` |
| Año bisiesto | `20240228` a `20240229`, `ACT/365` y `00365` bps | `1` día, interés `100` |
| Campos ausentes | Cinco campos en lugar de seis | `EXPECTED_6_FIELDS` |
| Campos extra | Siete campos | `EXPECTED_6_FIELDS` |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Identificador vacío | Primer campo vacío | `ACCOUNT_ID_REQUIRED` |
| Identificador largo | 17 caracteres | `ACCOUNT_ID_TOO_LONG` |
| Identificador con espacios | `DEP 001` | `ACCOUNT_ID_CONTAINS_SPACES` |
| Producto inválido | `BOND` | `INVALID_PRODUCT` |
| Principal corto | 11 dígitos | `PRINCIPAL_MUST_BE_12_DIGITS` |
| Principal no numérico | Letra en el principal | `PRINCIPAL_MUST_BE_12_DIGITS` |
| Principal cero | `000000000000` | `PRINCIPAL_MUST_BE_POSITIVE` |
| Tipo corto | 3 dígitos | `RATE_MUST_BE_5_DIGITS` |
| Tipo no numérico | Letra en el tipo | `RATE_MUST_BE_5_DIGITS` |
| Tipo fuera de rango | `10001` bps | `RATE_OUT_OF_RANGE` |
| Convención inválida | `ACT/364` | `INVALID_DAY_COUNT` |
| Fecha de última acumulación inválida | `20260230` | `INVALID_LAST_ACCRUAL_DATE` |
| Fecha futura | Última fecha posterior a la de proceso | `DATE_BEFORE_LAST_ACCRUAL` |
| Periodo demasiado largo | Más de 366 días | `ACCRUAL_PERIOD_TOO_LONG` |
| Lote solo válido | Dos cuentas válidas | RC `0`, sin rechazos |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Fecha de proceso ausente | No existe `data/process_date.dat` | RC `12` |
| Fecha de proceso inválida | `20260230` en `process_date.dat` | RC `12` |
| Entrada de cuentas ausente | No existe `data/accrual_accounts.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |

## Comprobaciones manuales recomendadas

- Cambiar la fecha de proceso a `20260228` y una fecha de última acumulación de `20250228` para observar 365 días reales y el límite de 366.
- Probar fechas con día 31 en `30E/360` (por ejemplo, última fecha `20260131` y proceso `20260228`).
- Revisar el tratamiento de espacios exteriores en los campos y de líneas con separadores adicionales.
- Repetir con un fichero de proceso con varias líneas: solo se lee la primera.

Los datos, cuentas y resultados de estas pruebas son ficticios y no constituyen una validación bancaria, contable ni fiscal. El proyecto no se ha probado en IBM z/OS.
