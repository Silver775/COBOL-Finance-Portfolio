# Casos de prueba — SEPACHECK

Ejecuta `make test` desde el directorio `SEPACHECK`. El script `tests/test_sepacheck.sh` trabaja en un directorio temporal y no modifica `data/payment_orders.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

- `ORD0001`: orden válida (`ACCEPTED` implícito por aparecer en `valid_orders.dat`).
- `ORD0002`: rechazada por `IBAN_CHECKSUM_FAILED`.
- `ORD0003`: rechazada por `AMOUNT_MUST_BE_POSITIVE`.
- `ORD0004`: rechazada por `UNSUPPORTED_CURRENCY`.
- `ORD0005`: orden válida.
- `ORD0006`: rechazada por `EXPECTED_6_FIELDS` (falta el beneficiario).
- Código de retorno de la ejecución: `4`.

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Orden válida | Campos válidos, IBAN ES con módulo 97 correcto | Línea normalizada en `valid_orders.dat` |
| Checksum de IBAN | Último dígito del IBAN alterado | `IBAN_CHECKSUM_FAILED` |
| Importe cero | `AMOUNT_CENTS = 000000000000` | `AMOUNT_MUST_BE_POSITIVE` |
| Importe no numérico | Letra en el importe | `AMOUNT_MUST_BE_12_DIGITS` |
| Importe corto | Menos de 12 dígitos | `AMOUNT_MUST_BE_12_DIGITS` |
| Divisa no admitida | `USD` | `UNSUPPORTED_CURRENCY` |
| Divisa demasiado larga | `EURX` | `UNSUPPORTED_CURRENCY` |
| Campos ausentes | Solo cinco campos | `EXPECTED_6_FIELDS` |
| Campos extra | Siete campos | `EXPECTED_6_FIELDS` |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Identificador largo | `ORDER_ID` de 21 caracteres | `ORDER_ID_TOO_LONG`, sin truncar en válidos |
| Identificador con espacios | `ORD 17` | `ORDER_ID_CONTAINS_SPACES` |
| IBAN corto | IBAN de 23 caracteres | `IBAN_LENGTH_INVALID` |
| IBAN no español | IBAN de 24 caracteres que no empieza por `ES` | `ONLY_ES_IBAN_SUPPORTED` |
| IBAN con caracteres no numéricos | Letras en la parte numérica | `IBAN_CONTAINS_INVALID_CHARACTERS` |
| Referencia vacía | `REFERENCE` vacío | `REFERENCE_REQUIRED` |
| Referencia larga | 36 caracteres | `REFERENCE_TOO_LONG` |
| Beneficiario vacío | `BENEFICIARY` vacío | `BENEFICIARY_REQUIRED` |
| Beneficiario largo | 41 caracteres | `BENEFICIARY_TOO_LONG` |
| Lote solo válido | Dos órdenes válidas | RC `0`, sin rechazos |
| Prefijo IBAN en minúsculas | `es` + 22 dígitos con dígito de control válido | Aceptada y normalizada a mayúsculas en `valid_orders.dat` |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Entrada inexistente | No existe `data/payment_orders.dat` | RC `12` |
| Directorio de salida inexistente | No existe `output/` | RC `12` |

## Comprobaciones manuales recomendadas

- Campos con espacios al principio o al final (deben normalizarse).
- IBAN en minúsculas en el prefijo `es` y resto numérico válido.
- Líneas próximas al límite de 256 caracteres y ficheros sin salto de línea final.
- Permisos insuficientes de lectura o escritura.

Los datos y resultados de estas pruebas son ficticios y no constituyen una validación bancaria ni una prueba de aceptación de un esquema SEPA real.
