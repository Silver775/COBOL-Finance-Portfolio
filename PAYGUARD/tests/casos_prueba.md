# Casos de prueba — PAYGUARD

Ejecuta `make test` desde el directorio `PAYGUARD`. El script trabaja en un directorio temporal y no sobrescribe `data/payments.dat` ni el resultado de una ejecución manual.

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Primera operación | Clave no vista y campos válidos | `ACCEPTED` |
| Reintento | Misma clave, comercio e importe; cambia TX_ID o estado | `DUPLICATE` |
| Conflicto de importe | Misma clave y comercio, importe distinto | `KEY_CONFLICT` |
| Conflicto de comercio | Misma clave e importe, comercio distinto | `KEY_CONFLICT` |
| Identificador vacío | TX_ID vacío | `INVALID` |
| Clave vacía | Clave de idempotencia vacía | `INVALID` |
| Comercio vacío | Comercio vacío | `INVALID` |
| Importe inválido | No numérico, cero o longitud incorrecta | `INVALID` |
| Estado no permitido | Estado distinto de `POSTED` y `RETRY` | `INVALID` |
| Estructura incorrecta | Menos o más de cinco campos, o línea vacía | `INVALID` |
| Longitud excedida | Cualquier campo supera su longitud máxima | `INVALID` |
| Lote vacío | Fichero sin registros | Cabecera y RC `0` |
| Capacidad | 3.001 claves únicas | 3.000 `ACCEPTED`, una `TABLE_FULL`, RC `4` |
| Fichero ausente | No existe `data/payments.dat` | Error de apertura y RC `12` |

Los resultados de negocio `DUPLICATE` no elevan por sí solos el código de retorno. Los registros inválidos, conflictos y desbordamientos de capacidad producen RC `4`; los errores de fichero producen RC `12`.
