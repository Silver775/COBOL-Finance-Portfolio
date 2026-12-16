# Diseño funcional de BANKRECON

## Objetivo

Comparar el extracto bancario con el libro interno agrupando las líneas por identificador de operación. La unidad de conciliación es la operación lógica, no cada apunte individual.

## Tratamiento

1. Se carga y valida el libro interno.
2. Se carga y valida el extracto bancario.
3. Se descartan del cálculo las líneas exactamente repetidas, que se cuentan como duplicados.
4. Se agrupan las líneas válidas por identificador y se acumulan sus importes con signo.
   Los campos se reciben en áreas amplias y se comprueba su longitud real antes de
   copiarlos: un identificador de más de 20 caracteres o una referencia de más de 30
   se rechazan como `INVALID_ROW` en lugar de truncarse y aceptarse. El registro se
   recorta de espacios finales antes de separar los campos para que la longitud de la
   última referencia sea exacta.
5. Se compara el importe neto de cada identificador presente en el banco con el neto del libro.
6. Se genera un informe de operaciones y registros inválidos.

## Criterio de importes

Los importes son enteros en unidades menores. Un signo `+` representa un apunte positivo y `-` un apunte negativo. Una reversión se modela como un apunte negativo con el mismo identificador lógico que el cargo original. No se usa coma flotante.

## Interpretación de estados

- `MATCH`: ambos netos son iguales.
- `PARTIAL_RECON`: ambos orígenes contienen el ID, existe más de una línea en al menos uno y los netos no coinciden. Es una excepción pendiente, no una conciliación automática de una parte.
- `AMOUNT_MISMATCH`: ambos orígenes contienen el ID, cada uno con una sola línea, y los importes difieren.
- `BANK_ONLY` / `CORE_ONLY`: la operación falta en uno de los orígenes.
- `INVALID_ROW`: la línea no supera las validaciones mínimas.

## Controles

- Fechas con validación de calendario y año bisiesto.
- Importe con signo y exactamente 12 dígitos.
- ID y referencia obligatorios, con longitud máxima de 20 y 30 caracteres respectivamente; los excesos se rechazan sin truncar.
- Línea vacía rechazada; líneas de hasta 256 caracteres.
- Duplicado exacto por comparación de la línea completa.
- Capacidad limitada a 2.000 líneas válidas distintas e IDs por origen, más 2.000 incidencias inválidas.
- Estado de fichero comprobado en aperturas, lecturas, escrituras y cierres.
- Ante un error de E/S o capacidad, se devuelve código de retorno 8 y no se presenta el lote como correcto.

## Limitaciones deliberadas

La clave de agrupación es el identificador de operación. No se realiza matching aproximado, tolerancia por comisiones, asignación uno-a-varios entre identificadores diferentes, conversión de divisas ni persistencia en base de datos. La búsqueda en tablas es lineal y el diseño está orientado a lotes pequeños de demostración.
