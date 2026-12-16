# PAYGUARD — funcionamiento

## Objetivo y alcance

PAYGUARD es un ejemplo batch de control de idempotencia. Lee intentos de pago de un fichero delimitado por `|`, conserva en memoria las claves válidas observadas durante la ejecución y emite una clasificación por registro. No autoriza pagos ni realiza movimientos financieros.

## Flujo de proceso

1. Abre el fichero de entrada y el de salida, comprobando `FILE STATUS`.
2. Escribe la cabecera del resultado.
3. Lee cada línea y comprueba que contiene exactamente cuatro separadores, cinco campos y longitudes compatibles con los receptores COBOL.
4. Valida los campos obligatorios, el importe positivo de doce dígitos y los estados permitidos (`POSTED` y `RETRY`).
5. Busca la clave entre las claves únicas aceptadas previamente.
6. Clasifica el registro como `ACCEPTED`, `DUPLICATE`, `KEY_CONFLICT`, `INVALID` o `TABLE_FULL`.
7. Escribe el resultado y comprueba el estado de escritura.
8. Cierra los ficheros, comprueba los cierres y muestra el resumen.

## Regla de idempotencia

La clave es el identificador de idempotencia. La primera aparición válida se almacena junto con comercio e importe. Si la clave vuelve a aparecer con los mismos valores de comercio e importe, se considera un reintento duplicado. Si cualquiera de esos dos valores cambia, se informa de un conflicto. El ID técnico y el estado del intento no forman parte de la comparación.

Los registros inválidos no reservan claves. La tabla admite 3.000 claves únicas; una nueva clave cuando se ha alcanzado ese límite se marca `TABLE_FULL`. Una clave ya existente se sigue clasificando como duplicado o conflicto aunque la tabla esté llena.

## Códigos de retorno

- `0`: procesamiento completado sin errores de datos ni conflictos.
- `4`: se han encontrado registros inválidos, conflictos o falta de capacidad.
- `12`: error de fichero que impide garantizar el resultado.

## Consideraciones de producción

La tabla en memoria solo evita duplicados dentro de una ejecución individual. Para idempotencia real entre procesos y reejecuciones se necesita persistencia transaccional compartida, una clave única con garantías de concurrencia, política de expiración y trazabilidad. También serían necesarios controles de autenticidad, autorización, límites de negocio y reconciliación con el sistema de pagos.
