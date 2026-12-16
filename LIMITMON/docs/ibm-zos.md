# Adaptación a IBM z/OS — LIMITMON

El fuente utiliza formato libre, asignación de ficheros por ruta de GnuCOBOL (`ASSIGN TO "ruta"`), tablas `OCCURS` en memoria de trabajo y aritmética binaria `COMP-5`. Nada de esto se ha compilado ni ejecutado en IBM z/OS; las notas y plantillas JCL son orientativas y requieren adaptación y prueba en la instalación concreta.

## Cambios de asignación

En `src/LIMITMON.cbl`, sustituye cada `ASSIGN TO "..."` por un nombre lógico DD:

| Fichero lógico | DD propuesto | Uso |
|---|---|---|
| `RATE-FILE` | `FXIN` | Tabla de divisas y tipos de cambio |
| `LIMIT-FILE` | `LIMITIN` | Límites por cliente |
| `EXPOSURE-FILE` | `EXPOIN` | Exposiciones |
| `UTILIZATION-FILE` | `UTILOUT` | Utilización por cliente |
| `REJECT-FILE` | `REJOUT` | Registros rechazados |

En el JCL de ejecución (`jcl/run.jcl`) se declara un DD por fichero. Los registros de este prototipo son líneas de texto de hasta 512 caracteres (`ORGANIZATION IS LINE SEQUENTIAL`), por lo que en z/OS conviene usar `RECFM=FB` con `LRECL` coherente (512 o el tamaño que fije la instalación) y revisar si el formato de línea secuencial de GnuCOBOL necesita conversión a fichero secuencial o particionado con delimitadores.

## Compilación

El miembro `jcl/compile.jcl` muestra una plantilla basada en el procedimiento IBM `IGYWCL`. Ajusta nombres de datasets, librerías y opciones a los estándares de la instalación; la disponibilidad del PROC y de sus pasos depende del entorno. El programa usa `FUNCTION TRIM`, `FUNCTION LENGTH`, `FUNCTION NUMVAL`, `FUNCTION UPPER-CASE` y `INSPECT ... TALLYING`. Las tablas `OCCURS` (50 divisas y 200 clientes) y los campos binarios `COMP-5` deben revisarse en Enterprise COBOL: comprueba tamaños y rangos (la conversión y la utilización requieren enteros de hasta 18 dígitos) y prueba la semántica de truncamiento y redondeo de `COMPUTE`. La búsqueda lineal en las tablas es deliberada por claridad didáctica; para volúmenes mayores podrían usarse tablas indexadas o `SEARCH`.

## Ejecución

`jcl/run.jcl` declara `FXIN`, `LIMITIN`, `EXPOIN`, `UTILOUT` y `REJOUT`. Asigna los ficheros de salida con `DISP=(NEW,CATLG,DELETE)` o la política de retención que corresponda. El programa comprueba `FILE STATUS` en apertura, lectura, escritura y cierre; en Enterprise COBOL los códigos devueltos y el tratamiento de errores deben probarse en la instalación concreta. Los ficheros de `data/` son ejemplos ficticios que habría que cargar en datasets con el mismo formato.

## Comportamiento y códigos de retorno

El programa devuelve `0` sin rechazos, excesos ni desbordamientos; `4` si hay rechazos o clientes por encima del límite; `8` si se desborda la capacidad de las tablas o se satura una exposición acumulada; y `12` ante errores de fichero. La forma de exponer `RETURN-CODE` al JCL depende del entorno; verifica cómo se propaga en tu instalación.

> No se ha generado un módulo de carga z/OS: requiere Enterprise COBOL, binder/link-edit y una instalación IBM. El binario Linux/Windows no es ejecutable en z/OS.
