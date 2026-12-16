# Casos de prueba — BANKRECON

Compila con `./build.sh` y ejecuta `./tests/test_bankrecon.sh` o `make test`.

## Resultado esperado con los datos incluidos

- 3 identificadores `MATCH` (incluye una operación cuyo cargo y reverso se compensan).
- 1 `AMOUNT_MISMATCH`.
- 1 `PARTIAL_RECON` por varios componentes con saldo residual.
- 1 `BANK_ONLY`.
- 1 `CORE_ONLY`.
- 1 reverso en el extracto bancario.
- Sin duplicados ni registros inválidos en la primera ejecución.

## Escenarios automatizados

1. Conciliación de los datos de ejemplo.
2. Agregado neto de cargo y reverso.
3. Operación con varios componentes y diferencia residual.
4. Línea exactamente duplicada.
5. Fecha imposible, registro incompleto, identificador con espacios, importe sin signo, identificador de 21 caracteres, referencia de 31 caracteres y registro interno inválido.
6. Más de 2.000 líneas bancarias: el proceso debe devolver código 8 y dejar vacío el informe, nunca un resultado parcial o antiguo.
7. Restauración de los ficheros de entrada originales al finalizar.
8. Comprobación de que un identificador excesivo no aparece truncado como operación válida.

## Escenarios manuales recomendados

- Fichero bancario vacío y libro interno con movimientos (todo `CORE_ONLY`).
- Libro interno vacío y extracto con movimientos (todo `BANK_ONLY`).
- Fecha bisiesta válida (`20240229`) y fecha no bisiesta inválida (`20230229`).
- Importe con signo incorrecto, letras o longitud distinta de 13 caracteres.
- Identificador o referencia vacíos, o con longitud superior a 20 y 30 caracteres.
- Fichero inexistente, sin permisos o con registros mayores que el tamaño admitido.
- Directorio de salida sin permisos de escritura.

Los escenarios manuales son recomendaciones y no se consideran superados hasta ejecutarlos en el entorno de compilación correspondiente.
