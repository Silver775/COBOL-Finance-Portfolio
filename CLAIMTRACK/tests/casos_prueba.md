# Casos de prueba — CLAIMTRACK

La suite ejecutable está en `tests/test_claimtrack.sh` y se lanza con `make test`.
Los datos de entrada se sustituyen temporalmente durante la prueba y se restauran
incluso si una aserción falla.

## Cobertura automatizada

- Expediente abierto con plazo vencido.
- Expediente con vencimiento exactamente dentro de cinco días (umbral inclusivo).
- Expediente cuyo vencimiento coincide con la fecha de proceso.
- Expediente abierto con más de cinco días.
- Expediente cerrado, aunque su fecha límite haya pasado.
- Fecha de calendario imposible (`20260230`).
- Años bisiestos: 2000 válido y 1900 no válido.
- Registro con número incorrecto de campos: el informe conserva sus identificadores y muestra `EXPECTED_6_FIELDS`.
- Registro con siete campos: se rechaza con `TOO_MANY_FIELDS`.
- Fecha de vencimiento anterior a la fecha de apertura.
- Estado no admitido y longitud excesiva de identificador.
- Identificador de expediente de 24 caracteres: se rechaza y en el informe aparece recortado a 20 caracteres.
- Motivo de rechazo en registros inválidos y motivo de entrada en registros válidos.
- Fichero vacío: debe generar únicamente la cabecera del informe.

## Comprobaciones manuales recomendadas

- Identificadores vacíos y longitudes superiores a los máximos documentados.
- Fecha no numérica, año anterior a 1601 y años bisiestos (incluidos 1900 y 2000).
- Estado distinto de `OPEN` o `CLOSED`.
- Motivo vacío o demasiado largo.
- Registro con más de seis campos.
- Ficheros inexistentes, permisos insuficientes y errores de escritura.
- Volumen superior a 999.999 expedientes; antes de producción se debe dimensionar
  y probar el volumen máximo esperado.

Las pruebas usan GNU `date` y están orientadas al runner Ubuntu de GitHub Actions.
No constituyen una prueba de aceptación bancaria ni validan reglas de esquemas de tarjeta.
