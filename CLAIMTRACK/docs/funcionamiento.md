# CLAIMTRACK — funcionamiento y reglas

## Flujo batch

1. Obtiene la fecha de proceso del sistema.
2. Abre `data/claims.dat` para lectura y `output/claims_status.dat` para escritura.
3. Escribe la cabecera del informe.
4. Lee cada línea y comprueba que contiene exactamente seis campos delimitados por `|`.
5. Valida obligatoriedad y longitud de los campos, el estado, las fechas de calendario y que el vencimiento no sea anterior a la apertura.
6. Calcula la diferencia entre la fecha de vencimiento y la fecha de proceso.
7. Clasifica el expediente y escribe una línea de resultado.
8. Cierra los ficheros, comprueba los estados de E/S y muestra el resumen.

## Reglas

- `CLOSED`: el estado de negocio es `CLOSED`. La clasificación de cerrado prevalece sobre el vencimiento.
- `OVERDUE`: expediente `OPEN` con días restantes negativos.
- `DUE_SOON`: expediente `OPEN` con entre cero y cinco días restantes, ambos incluidos.
- `OPEN`: expediente `OPEN` con más de cinco días restantes.
- `INVALID_DATE`: fecha de apertura o vencimiento inválida.
- `INVALID_RECORD`: estructura, longitudes, estado o relación entre fechas inválidos.

Los días se calculan como días naturales, no hábiles. No se aplican festivos ni calendarios específicos de una red de tarjetas.

## Robustez

El programa comprueba los estados de apertura, lectura, escritura y cierre. Los registros funcionalmente inválidos se contabilizan y se escriben en el informe sin abortar el lote. Un error de E/S provoca terminación con código de retorno distinto de cero.

En el informe, los registros válidos conservan el `REASON_CODE` recibido. Los registros inválidos llevan `DAYS_TO_DUE` a cero e informan en `REASON` del diagnóstico de validación: `EXPECTED_6_FIELDS`, `TOO_MANY_FIELDS`, `FIELD_LENGTH_OR_EMPTY`, `INVALID_STATUS`, `INVALID_OPEN_DATE`, `INVALID_DUE_DATE` o `DUE_BEFORE_OPEN`. Para mantener la trazabilidad, los identificadores de las filas inválidas se recortan a 20 y 24 caracteres, respectivamente, si superaban la longitud de la columna.

El programa no puede garantizar la detección de todos los errores físicos o de infraestructura del sistema operativo; deben añadirse controles operativos y monitorización en el entorno de despliegue.

## Estructura de registro

`CLAIM_ID|TRANSACTION_ID|OPEN_DATE|DUE_DATE|STATUS|REASON_CODE`

Los identificadores y el motivo son obligatorios. Las fechas deben seguir `YYYYMMDD`. El estado solo admite `OPEN` y `CLOSED`.

## Alcance

Es una práctica de portfolio. No sustituye una plataforma real de chargebacks ni contiene reglas oficiales de marcas de tarjeta. El SLA de cinco días es ilustrativo.
