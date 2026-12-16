# SEPACHECK — funcionamiento

## Objetivo y alcance

SEPACHECK es un prototipo batch que prevalida órdenes de pago SEPA en formato de texto delimitado por `|`. Separa las órdenes que cumplen las reglas mínimas de formato de las que no, y escribe un motivo de rechazo por cada orden descartada. No ejecuta pagos ni consulta sistemas bancarios. Los registros de ejemplo son ficticios.

## Flujo de proceso

1. Abre `data/payment_orders.dat` para lectura y `output/valid_orders.dat` y `output/rejected_orders.dat` para escritura, comprobando `FILE STATUS`.
2. Escribe las cabeceras de ambos ficheros de salida.
3. Lee cada línea y comprueba que no está vacía y que contiene exactamente seis campos delimitados por `|`.
4. Valida cada campo sobre el valor recibido antes de truncarlo: obligatoriedad, longitud máxima, espacios en `ORDER_ID`, formato del IBAN, dígito de control módulo 97, importe de doce dígitos positivo, divisa `EUR`, referencia y beneficiario.
5. Si la orden es válida, incrementa el contador de válidas y la escribe en `valid_orders.dat` con los campos recortados.
6. Si la orden es rechazada, incrementa el contador de rechazadas y escribe `ORDER_ID|IBAN|REASON` en `rejected_orders.dat`.
7. Cierra los ficheros, comprueba el estado de cierre y muestra el resumen.

Los registros inválidos no detienen el lote. Un error de apertura, lectura, escritura o cierre marca la ejecución como fallida.

## Reglas de validación

- La entrada debe tener exactamente seis campos:
  `ORDER_ID|IBAN|AMOUNT_CENTS|CURRENCY|REFERENCE|BENEFICIARY`.
- Los espacios exteriores de cada campo se eliminan antes de validar y de escribir la salida.
- `ORDER_ID`: obligatorio, de 1 a 20 caracteres, sin espacios interiores.
- `IBAN`: obligatorio, exactamente 24 caracteres, prefijo `ES` (sin distinguir mayúsculas/minúsculas en el prefijo) seguido de 22 dígitos, con resto módulo 97 igual a 1.
- `AMOUNT_CENTS`: obligatorio, exactamente 12 dígitos numéricos y distinto de `000000000000`.
- `CURRENCY`: obligatorio, exactamente 3 caracteres y valor `EUR`.
- `REFERENCE`: obligatorio, de 1 a 35 caracteres.
- `BENEFICIARY`: obligatorio, de 1 a 40 caracteres.

Cuando un campo supera la longitud de su columna de salida, el motivo de rechazo se calcula con la longitud real recibida. En el fichero de rechazados, `ORDER_ID` e `IBAN` se muestran truncados a 20 y 24 caracteres respectivamente para conservar la trazabilidad sin romper el número de columnas.

## Motivos de rechazo

`EMPTY_RECORD`, `EXPECTED_6_FIELDS`, `ORDER_ID_REQUIRED`, `ORDER_ID_TOO_LONG`, `ORDER_ID_CONTAINS_SPACES`, `IBAN_REQUIRED`, `IBAN_LENGTH_INVALID`, `ONLY_ES_IBAN_SUPPORTED`, `IBAN_CONTAINS_INVALID_CHARACTERS`, `IBAN_CHECKSUM_FAILED`, `AMOUNT_MUST_BE_12_DIGITS`, `AMOUNT_MUST_BE_POSITIVE`, `UNSUPPORTED_CURRENCY`, `REFERENCE_REQUIRED`, `REFERENCE_TOO_LONG`, `BENEFICIARY_REQUIRED`, `BENEFICIARY_TOO_LONG`.

El primer motivo aplicable según el orden de validación anterior es el que se informa.

## Códigos de retorno

- `0`: lote procesado sin órdenes rechazadas.
- `4`: lote procesado con una o más órdenes rechazadas.
- `12`: error de apertura, lectura, escritura o cierre de ficheros.

## Consideraciones y límites

El registro de entrada es de 256 caracteres. Una línea más larga puede quedar truncada por el runtime de GnuCOBOL; los controles de longitud se aplican sobre el registro leído. El prototipo no valida existencia de cuentas, titularidad, saldo, sanciones, mandato, BIC, reglas de negocio EPC ni conectividad con un clearing. Tampoco implementa persistencia, auditoría ni control de concurrencia.

Antes de un uso real habría que ampliar el modelo de datos, parametrizar límites y divisas, añadir trazabilidad, tratamiento centralizado de errores y pruebas de integración con los sistemas de la entidad.
