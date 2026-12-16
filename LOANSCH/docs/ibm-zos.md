# Adaptación a IBM z/OS — LOANSCH

El fuente utiliza formato libre, asignación de ficheros por ruta de GnuCOBOL (`ASSIGN TO "ruta"`) y aritmética binaria `COMP-5`. Nada de esto se ha compilado ni ejecutado en IBM z/OS; las notas y plantillas JCL son orientativas y requieren adaptación y prueba en la instalación concreta.

## Cambios de asignación

En `src/LOANSCH.cbl`, sustituye cada `ASSIGN TO "..."` por un nombre lógico DD:

| Fichero lógico | DD propuesto | Uso |
|---|---|---|
| `LOAN-FILE` | `LOANIN` | Solicitudes de préstamo |
| `SCHEDULE-FILE` | `SCHEDOUT` | Calendario de amortización |
| `SUMMARY-FILE` | `SUMOUT` | Resumen por préstamo |
| `REJECT-FILE` | `REJOUT` | Préstamos rechazados |

En el JCL de ejecución (`jcl/run.jcl`) se declara un DD por fichero. Los registros de este prototipo son líneas de texto de hasta 512 caracteres (`ORGANIZATION IS LINE SEQUENTIAL`), por lo que en z/OS conviene usar `RECFM=FB` con `LRECL` coherente (512 o el tamaño que fije la instalación) y revisar si el formato de línea secuencial de GnuCOBOL necesita conversión a fichero secuencial o particionado con delimitadores.

## Compilación

El miembro `jcl/compile.jcl` muestra una plantilla basada en el procedimiento IBM `IGYWCL`. Ajusta nombres de datasets, librerías y opciones a los estándares de la instalación; la disponibilidad del PROC y de sus pasos depende del entorno. El programa usa `FUNCTION TRIM`, `FUNCTION LENGTH`, `FUNCTION NUMVAL` y aritmética entera de 64 bits. Conviene confirmar que la versión de Enterprise COBOL instalada soporta las funciones empleadas y revisar los rangos de los campos `COMP-5` o su equivalente `COMP` con tamaño explícito: los productos intermedios del cálculo de intereses pueden requerir hasta 18 dígitos. El bucle de búsqueda binaria y la simulación de hasta 360 meses no dependen de características específicas de GnuCOBOL, pero deben verificarse con pruebas en la plataforma.

## Ejecución

`jcl/run.jcl` declara `LOANIN`, `SCHEDOUT`, `SUMOUT` y `REJOUT`. Asigna los ficheros de salida con `DISP=(NEW,CATLG,DELETE)` o la política de retención que corresponda. El programa comprueba `FILE STATUS` en apertura, lectura, escritura y cierre; en Enterprise COBOL los códigos devueltos y el tratamiento de errores deben probarse en la instalación concreta. `data/loan_requests.dat` es un fichero de ejemplo ficticio que habría que cargar en un dataset con el mismo formato.

## Comportamiento y códigos de retorno

El programa devuelve `0` si no hay préstamos rechazados, `4` si hay alguno y `12` ante errores de fichero. La forma de exponer `RETURN-CODE` al JCL depende del entorno; verifica cómo se propaga en tu instalación.

> No se ha generado un módulo de carga z/OS: requiere Enterprise COBOL, binder/link-edit y una instalación IBM. El binario Linux/Windows no es ejecutable en z/OS.
