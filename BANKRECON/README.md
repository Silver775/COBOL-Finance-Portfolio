# BANKRECON — Conciliación bancaria por operación

**[Read this documentation in English](README.en.md)**

BANKRECON es una aplicación de portfolio escrita en COBOL que compara movimientos de un extracto bancario con los registros de un libro interno. Agrupa componentes que comparten identificador, calcula su importe neto y detecta diferencias, operaciones ausentes, reversos y líneas duplicadas.

> **Alcance:** proyecto demostrativo con datos completamente ficticios. No es un producto bancario certificado, no implementa reglas de una cámara de compensación y no debe conectarse a sistemas de producción.

## Problema que resuelve

En procesos de conciliación es habitual que una operación lógica aparezca desglosada en varias líneas: cargo y reverso, varios componentes de liquidación o ajustes. Comparar cada línea de forma aislada puede producir falsos descuadres. BANKRECON agrupa por identificador y compara el saldo neto entre las dos fuentes.

## Funcionalidades

- Lectura por lotes de dos ficheros secuenciales.
- Agrupación de varias líneas por identificador de operación.
- Suma de importes con signo; los importes negativos representan reversos o anulaciones.
- Detección de duplicados exactos de línea, sin confundirlos con componentes distintos de una misma operación.
- Validación de estructura, identificador, referencia, fecha calendario e importe.
- Clasificación de operaciones conciliadas, con diferencia, parciales o ausentes en uno de los orígenes.
- Informe de detalle con importes netos, número de componentes, reversos y diferencia.
- Comprobación de estados de fichero y fallo controlado ante errores de lectura, escritura o capacidad.

## Requisitos

- GNU/Linux (o UNIX compatible con Bash y GnuCOBOL).
- GnuCOBOL 3.x y el comando `cobc` en `PATH`.
- No requiere bases de datos ni dependencias de terceros en tiempo de ejecución.

En Debian/Ubuntu:

```bash
sudo apt-get update
sudo apt-get install -y gnucobol
```

## Compilar y ejecutar

Desde el directorio `BANKRECON`:

```bash
./build.sh
./run.sh
```

O mediante Make:

```bash
make
make run
make test
```

El binario se genera en `bin/BANKRECON`. Las rutas de datos son relativas al directorio `BANKRECON`, por lo que debe ejecutarse desde ese directorio (los scripts ya lo hacen).

## Formato de entrada

Ambos ficheros son texto UTF-8/ASCII, sin cabecera, con cuatro campos separados por `|`:

```text
OPERATION_ID|YYYYMMDD|SIGNED_MINOR_UNITS|REFERENCE
```

Ejemplo:

```text
PAY-1001|20261201|+000000012500|CARD-SETTLEMENT
PAY-1001|20261202|-000000002000|REVERSAL-001
```

| Campo | Regla |
|---|---|
| `OPERATION_ID` | Obligatorio, hasta 20 caracteres, sin espacios. Es la clave de agrupación. |
| `YYYYMMDD` | Fecha obligatoria y válida en calendario, incluido el año bisiesto. |
| `SIGNED_MINOR_UNITS` | Signo `+` o `-` seguido de exactamente 12 dígitos. Ej.: `+000000012500` equivale a 125,00 en la unidad monetaria menor. |
| `REFERENCE` | Obligatoria, hasta 30 caracteres. |

- `data/bank_movements.dat`: extracto bancario.
- `data/core_movements.dat`: libro del sistema interno.
- Los campos que superan la longitud máxima indicada se rechazan como `INVALID_ROW`; no se truncan para aceptarlos.
- Las líneas se leen en un registro de 256 caracteres; una línea más larga puede quedar truncada por el runtime y queda fuera del formato admitido.
- Los importes se expresan en unidades menores (por ejemplo, céntimos), sin separador decimal ni símbolo de moneda.
- No se mezclan divisas: la moneda debe ser homogénea en cada lote y queda fuera del formato de esta versión.

## Reglas de conciliación

1. Cada origen se agrupa por `OPERATION_ID`.
2. Las líneas idénticas en todos sus campos se consideran duplicados exactos, se excluyen del cálculo y se contabilizan.
3. Las líneas distintas con el mismo identificador se consideran componentes de una operación; sus importes con signo se suman.
4. Si el identificador aparece en ambos orígenes y los netos coinciden, el resultado es `MATCH`.
5. Si los netos difieren y al menos uno de los lados tiene más de una línea, el resultado es `PARTIAL_RECON` (requiere revisión del saldo residual; no significa que la diferencia esté resuelta).
6. Si los netos difieren y ambos lados tienen una sola línea, el resultado es `AMOUNT_MISMATCH`.
7. Los identificadores que solo aparecen en el extracto se clasifican como `BANK_ONLY`; los que solo aparecen en el libro interno, como `CORE_ONLY`.
8. Una línea inválida se registra como `INVALID_ROW` y no participa en los totales.

### Estados del informe

| Estado | Significado |
|---|---|
| `MATCH` | El neto bancario y el neto interno coinciden. |
| `PARTIAL_RECON` | Hay varios componentes y el neto difiere; requiere investigar el saldo residual. |
| `AMOUNT_MISMATCH` | El identificador existe en ambos orígenes, pero los netos no coinciden. |
| `BANK_ONLY` | La operación solo aparece en el extracto bancario. |
| `CORE_ONLY` | La operación solo aparece en el libro interno. |
| `INVALID_ROW` | Registro con estructura o datos no válidos. Incluye origen y contenido recibido. |

Los duplicados exactos se excluyen del neto y se reflejan en el contador de consola. No se consideran duplicados las líneas con el mismo identificador pero distinta fecha, importe o referencia: pueden ser componentes legítimos o reversos.

## Salida e interpretación

El programa genera `output/reconciliation_report.dat`, con cabecera y una línea por identificador agrupado, más las incidencias de entrada. Las columnas son:

```text
OPERATION_ID|STATUS|BANK_NET_MINOR|CORE_NET_MINOR|BANK_ROWS|CORE_ROWS|BANK_REVERSALS|CORE_REVERSALS|DIFFERENCE_MINOR|DETAIL
```

`DIFFERENCE_MINOR` se calcula como **neto bancario menos neto interno**. En una operación `CORE_ONLY`, el neto bancario y su número de líneas son cero y la diferencia es el negativo del neto interno. Los campos numéricos del informe están formateados para lectura humana; los espacios de relleno pueden aparecer antes de las cifras.

El resumen de consola incluye contadores de estados, duplicados, inválidos y reversos.

## Pruebas automatizadas

```bash
make test
# o
./tests/test_bankrecon.sh
```

Las pruebas de integración cubren:

- Coincidencia exacta y diferencia de importe.
- Operación presente solo en uno de los orígenes.
- Cargo y reverso que se compensan mediante el neto.
- Operación con varios componentes y saldo residual (`PARTIAL_RECON`).
- Duplicado exacto de línea.
- Fecha imposible, registros incompletos, identificador con espacios, importe inválido e identificador o referencia con longitud excesiva en ambos orígenes.
- Superación de capacidad, código de retorno 8 e informe vacío.

El script guarda y restaura los ficheros de ejemplo incluso si una prueba falla. La salida de conciliación se regenera en cada ejecución.

## Capacidad y comportamiento ante errores

- Máximo de 2.000 líneas válidas distintas por origen y 2.000 identificadores agrupados por origen. Las repeticiones exactas se descartan antes de reservar una entrada.
- Máximo de 2.000 incidencias inválidas almacenadas para el informe.
- Si se supera una capacidad, el lote termina con código distinto de cero en lugar de producir un informe aparentemente completo.
- Los duplicados exactos no consumen una nueva entrada de operación, pero sí se buscan en la tabla de líneas vistas.
- La búsqueda en tablas es lineal; es una implementación didáctica para lotes pequeños, no una solución de alto volumen.
- Los importes usan enteros en unidades menores; no hay redondeo de coma flotante. Se comprueba el desbordamiento aritmético y se cancela el lote si el neto no cabe en el campo de trabajo.

## Integración continua en GitHub

El workflow `../.github/workflows/cobol-build.yml` instala GnuCOBOL en un runner Ubuntu, compila BANKRECON y ejecuta sus pruebas en cada `push` y `pull_request`. Si ambos pasos terminan correctamente, publica el binario Linux como artefacto de la ejecución.

El ejecutable Linux generado por GitHub Actions no es un binario z/OS ni debe subirse como si fuese portable entre plataformas.

## IBM z/OS

El fuente de esta versión usa asignaciones de ficheros por ruta y `LINE SEQUENTIAL`, adecuadas para la compilación GnuCOBOL. **No se declara compatibilidad IBM certificada ni ejecución directa en z/OS.** Para ese entorno hay que adaptar `FILE-CONTROL`, organización y atributos de datasets, DD names, longitudes de registro y JCL, y compilar/probar con la versión instalada de Enterprise COBOL. Consulta `docs/ibm-zos.md`; las plantillas JCL son orientativas.

## Estructura

```text
BANKRECON/
├── src/BANKRECON.cbl
├── data/                 # Datos de ejemplo ficticios
├── output/               # Informe generado
├── tests/                # Pruebas de integración
├── docs/                 # Diseño funcional y notas z/OS
├── jcl/                  # Plantillas JCL orientativas
├── bin/                  # Binario generado al compilar
├── build.sh
├── run.sh
└── Makefile
```

## Historial de cambios

Consulta [CHANGELOG.md](CHANGELOG.md).

## Licencia

MIT. Consulta `../LICENSE`.
