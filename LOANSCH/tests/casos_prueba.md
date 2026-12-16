# Casos de prueba — LOANSCH

Ejecuta `make test` desde el directorio `LOANSCH`. El script `tests/test_loansch.sh` trabaja en un directorio temporal y no modifica `data/loan_requests.dat` ni los ficheros de salida de una ejecución manual.

## Resultado esperado con los datos incluidos

| Préstamo | Principal | Tipo (bps) | Plazo | Cuota mensual | Última cuota | Meses | Interés total | Total pagado |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `LOAN-2026-001` | `10000000` | `00650` | `012` | `862965` | `862955` | `012` | `355570` | `10355570` |
| `LOAN-2026-002` | `000000120000` | `00000` | `003` | `40000` | `40000` | `003` | `0` | `120000` |
| `LOAN-2026-003` | `000000100000` | `10000` | `001` | `108333` | `108333` | `001` | `8333` | `108333` |

- `LOAN-BAD-001`: rechazado por `TERM_OUT_OF_RANGE` (`000`).
- Válidos: `3`; rechazados: `1`; filas de calendario: `16` (12 + 3 + 1).
- Código de retorno de la ejecución: `4`.

Ejemplo de las primeras y la última fila del calendario de `LOAN-2026-001`:

```text
LOAN-2026-001|001|00000000862965|00000000054167|00000000808798|00000009191202
LOAN-2026-001|002|00000000862965|00000000049786|00000000813179|00000008378023
LOAN-2026-001|012|00000000862955|00000000004649|00000000858306|00000000000000
```

## Cobertura automatizada

| Caso | Entrada / condición | Resultado esperado |
|---|---|---|
| Lote mixto | 4 préstamos válidos y 16 rechazos | `19` filas de calendario, `4` resúmenes, `16` rechazos, RC `4` |
| Préstamo con interés | `10000000` céntimos, `00650` bps, `012` meses | Cuota `862965`, última `862955`, interés total `355570`, total `10355570` |
| Interés cero | `120000` céntimos, `00000` bps, `003` meses | Cuota `40000`, 3 cuotas iguales, interés `0` |
| Un solo mes | `100000` céntimos, `10000` bps, `001` mes | Interés `8333`, pago `108333` |
| Redondeo al céntimo | `000000000005` céntimos, `00000` bps, `004` meses | Cuota `2`, liquidación en 3 meses (`2`, `2`, `1`) |
| Campos ausentes | Tres campos | `EXPECTED_4_FIELDS` |
| Campos extra | Cinco campos | `EXPECTED_4_FIELDS` |
| Línea vacía | Línea en blanco | `EMPTY_RECORD` |
| Identificador vacío | Primer campo vacío | `LOAN_ID_REQUIRED` |
| Identificador largo | 21 caracteres | `LOAN_ID_TOO_LONG` |
| Identificador con espacios | `LOAN 001` | `LOAN_ID_CONTAINS_SPACES` |
| Principal corto | 11 dígitos | `PRINCIPAL_MUST_BE_12_DIGITS` |
| Principal no numérico | Letra en el principal | `PRINCIPAL_MUST_BE_12_DIGITS` |
| Principal cero | `000000000000` | `PRINCIPAL_MUST_BE_POSITIVE` |
| Tipo corto | 3 dígitos | `RATE_MUST_BE_5_DIGITS` |
| Tipo no numérico | Letra en el tipo | `RATE_MUST_BE_5_DIGITS` |
| Tipo fuera de rango | `10001` bps | `RATE_OUT_OF_RANGE` |
| Plazo corto | 2 dígitos | `TERM_MUST_BE_3_DIGITS` |
| Plazo no numérico | Letra en el plazo | `TERM_MUST_BE_3_DIGITS` |
| Plazo cero | `000` meses | `TERM_OUT_OF_RANGE` |
| Plazo excesivo | `361` meses | `TERM_OUT_OF_RANGE` |
| Lote solo válido | Préstamo de un mes | RC `0`, sin rechazos |
| Lote vacío | Fichero sin registros | Cabeceras y RC `0` |
| Entrada ausente | No existe `data/loan_requests.dat` | RC `12` |
| Directorio de salida ausente | No existe `output/` | RC `12` |

## Comprobaciones manuales recomendadas

- Préstamos con tipos `00000`, `10000` y plazos `001`, `360` para revisar los extremos.
- Principales pequeños (`000000000001`, `000000000005`, `000000000010`) para observar la liquidación anticipada por redondeo al céntimo.
- Revisar que la suma de `INTEREST_CENTS` y `PRINCIPAL_CENTS` de cada fila coincide con `PAYMENT_CENTS` y que el saldo final es cero.
- Ejecutar con un fichero sin salto de línea final y con espacios exteriores en los campos.

Los datos, préstamos y resultados de estas pruebas son ficticios y no constituyen una oferta de crédito ni una validación financiera o regulatoria. El proyecto no se ha probado en IBM z/OS.
