# Casos de prueba — ARAGING

Ejecuta `make test` desde el directorio `ARAGING`. El script `tests/test_araging.sh` trabaja en un directorio temporal y no modifica `data/process_date.dat`, `data/open_invoices.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

Fecha de proceso: `20261231`.

| Factura | Cliente | Vencimiento | Días vencidos | Tramo | Importe |
|---|---|---|---|---:|---|---:|
| `INV-2026-001` | `CUST-ALPHA` | `20270115` | `-15` | `CURRENT` | 1200000 |
| `INV-2026-002` | `CUST-ALPHA` | `20261201` | `30` | `1-30` | 500000 |
| `INV-2026-003` | `CUST-BETA` | `20261115` | `46` | `31-60` | 750000 |
| `INV-2026-004` | `CUST-BETA` | `20261001` | `91` | `OVER_90` | 250000 |
| `INV-2026-005` | `CUST-GAMMA` | `20260801` | `152` | `OVER_90` | 100000 |
| `INV-2026-006` | `CUST-ALPHA` | `20261231` | `0` | `CURRENT` | 1 |
| `INV-2026-007` | `CUST-DELTA` | `20260230` | — | Rechazada: `INVALID_DUE_DATE` | 100000 |

| Cliente | `CURRENT` | `1-30` | `31-60` | `61-90` | `>90` | `TOTAL` | Facturas |
|---|---:|---:|---:|---:|---:|---:|---:|
| `CUST-ALPHA` | 1200001 | 500000 | 0 | 0 | 0 | 1700001 | 3 |
| `CUST-BETA` | 0 | 0 | 750000 | 0 | 250000 | 1000000 | 2 |
| `CUST-GAMMA` | 0 | 0 | 0 | 0 | 100000 | 100000 | 1 |

- Total válidas: `6`; rechazadas: `1`.
- Saldo total pendiente: `2800001` céntimos.
- Código de retorno de la ejecución: `4`.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 11 facturas válidas y 16 rechazos en un mismo fichero | 4 clientes, 11 válidas, 16 rechazos, RC `4` |
| Vencimiento futuro | Vence después de la fecha de proceso | `CURRENT` |
| Vence el mismo día | `DUE_DATE` igual a la fecha de proceso | `CURRENT`, `0` días |
| Límite 1 día | Vencimiento un día antes | Tramo `1-30` |
| Límite 30 días | `20261201` frente a `20261231` | Tramo `1-30` |
| Límite 31 días | `20261130` frente a `20261231` | Tramo `31-60` |
| Límite 60 días | `20261101` frente a `20261231` | Tramo `31-60` |
| Límite 61 días | `20261031` frente a `20261231` | Tramo `61-90` |
| Límite 90 días | `20261002` frente a `20261231` | Tramo `61-90` |
| Límite 91 días | `20261001` frente a `20261231` | Tramo `OVER_90` |
| Agregación | Varias facturas del mismo cliente en tramos distintos | Suma por tramo, total y contador |
| Orden de clientes | Clientes intercalados en la entrada | Orden de primera aparición |
| Recorte de espacios | Espacios exteriores en todos los campos | IDs y fecha recortados; factura aceptada |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Campos ausentes | Tres campos | `EXPECTED_4_FIELDS` |
| Campos extra | Cinco campos | `EXPECTED_4_FIELDS` |
| Identificador vacío | Primer campo vacío | `INVOICE_ID_REQUIRED` |
| Identificador largo | 17 caracteres | `INVOICE_ID_TOO_LONG` (ID truncado a 16 en el rechazo) |
| Identificador con espacios | `INV SPACE` | `INVOICE_ID_CONTAINS_SPACES` |
| Cliente vacío | Segundo campo vacío | `CUSTOMER_ID_REQUIRED` |
| Cliente largo | 13 caracteres | `CUSTOMER_ID_TOO_LONG` |
| Cliente con espacios | `CUST A` | `CUSTOMER_ID_CONTAINS_SPACES` |
| Fecha inexistente | `20260230` | `INVALID_DUE_DATE` |
| Fecha corta | 7 dígitos | `INVALID_DUE_DATE` |
| Mes inválido | `20261301` | `INVALID_DUE_DATE` |
| Saldo corto | 11 dígitos | `OUTSTANDING_MUST_BE_12_DIGITS` |
| Saldo no numérico | Letra en el saldo | `OUTSTANDING_MUST_BE_12_DIGITS` |
| Saldo cero | `000000000000` | `OUTSTANDING_MUST_BE_POSITIVE` |
| Identificador duplicado | Repite `INV-A1` | `DUPLICATE_INVOICE_ID` |
| Año bisiesto | Proceso `20240229`; vencimiento `20240228` y `20240229` | `1` día y `0` días, RC `0` |
| Lote solo válido | Dos facturas del mismo cliente | RC `0`, sin rechazos |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Fecha de proceso ausente | No existe `data/process_date.dat` | RC `12` |
| Fecha de proceso inválida | `20260230` | RC `12` |
| Fecha de proceso vacía | Fichero de 0 bytes | RC `12` |
| Entrada de facturas ausente | No existe `data/open_invoices.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |
| Capacidad de clientes | 101 clientes distintos | 100 clientes, `CAPACITY_EXCEEDED`, RC `8` |
| Capacidad de facturas | 501 facturas del mismo cliente | 500 facturas, `CAPACITY_EXCEEDED`, RC `8` |

## Comprobaciones manuales recomendadas

- Cambiar la fecha de proceso para observar cómo cambian los tramos de las mismas facturas.
- Añadir una factura con vencimiento el 31 de diciembre y proceso el 31 de diciembre para confirmar `0` días y tramo `CURRENT`.
- Repetir con fechas de años bisiestos y con el 29 de febrero como fecha de proceso.
- Revisar el recorte de espacios exteriores en los campos y el rechazo de líneas con separadores adicionales.

Los datos, clientes y resultados de estas pruebas son ficticios y no constituyen una validación contable, bancaria ni de crédito. El proyecto no se ha probado en IBM z/OS.
