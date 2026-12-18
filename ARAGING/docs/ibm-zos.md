# Adaptación a IBM z/OS — ARAGING

El fuente utiliza formato libre, asignación de ficheros por ruta de GnuCOBOL (`ASSIGN TO "ruta"`) y aritmética binaria `COMP-5`. Nada de esto se ha compilado ni ejecutado en IBM z/OS; las notas y plantillas JCL son orientativas y requieren adaptación y prueba en la instalación concreta.

## Cambios de asignación

En `src/ARAGING.cbl`, sustituye cada `ASSIGN TO "..."` por un nombre lógico DD:

| Fichero lógico | DD propuesto | Uso |
|---|---|---|
| `PROCESS-DATE-FILE` | `PROCDD` | Fecha de proceso `YYYYMMDD` |
| `INVOICE-FILE` | `INVDD` | Lote de facturas pendientes |
| `AGING-FILE` | `AGINGDD` | Informe de aging por cliente |
| `REJECT-FILE` | `REJDD` | Facturas rechazadas |

En el JCL de ejecución (`jcl/run.jcl`) se declara un DD por fichero. Los registros de este prototipo son líneas de texto de hasta 512 caracteres (`ORGANIZATION IS LINE SEQUENTIAL`), por lo que en z/OS conviene usar `RECFM=FB` con `LRECL` coherente (512 o el tamaño que fije la instalación) y revisar si el formato de línea secuencial de GnuCOBOL necesita conversión a fichero secuencial o particionado con delimitadores.

## Compilación

El miembro `jcl/compile.jcl` muestra una plantilla basada en el procedimiento IBM `IGYWCL`. Ajusta nombres de datasets, librerías y opciones a los estándares de la instalación; la disponibilidad del PROC y de sus pasos depende del entorno. El programa usa `FUNCTION TRIM`, `FUNCTION LENGTH`, `FUNCTION UPPER-CASE`, `FUNCTION NUMVAL`, `FUNCTION INTEGER-OF-DATE`, `FUNCTION MOD`, `INSPECT` y tablas `OCCURS`; conviene confirmar que la versión de Enterprise COBOL instalada soporta todas ellas y que la semántica de `COMP-5` o su sustituto (`COMP` con tamaño explícito) reproduce los rangos esperados. Los importes por cliente usan hasta 15 dígitos y el total global 18 dígitos; en Enterprise COBOL puede ser necesario revisar el tamaño binario y el truncamiento.

## Ejecución

`jcl/run.jcl` declara `PROCDD`, `INVDD`, `AGINGDD` y `REJDD`. Asigna `PROCDD` a un dataset con la fecha de proceso y `INVDD` al lote de facturas con el mismo formato que `data/open_invoices.dat`. Asigna los ficheros de salida con `DISP=(NEW,CATLG,DELETE)` o la política de retención que corresponda. El programa comprueba `FILE STATUS` en apertura, lectura, escritura y cierre; en Enterprise COBOL los códigos devueltos y el tratamiento de errores deben probarse en la instalación concreta.

## Comportamiento y códigos de retorno

El programa devuelve `0` si no hay rechazos ni desbordamientos, `4` si hay facturas rechazadas, `8` si se supera la tabla de facturas aceptadas o la de clientes, y `12` ante errores de fichero o fecha de proceso ausente, vacía o inválida. La forma de exponer `RETURN-CODE` al JCL depende del entorno; verifica cómo se propaga en tu instalación.

> No se ha generado un módulo de carga z/OS: requiere Enterprise COBOL, binder/link-edit y una instalación IBM. El binario Linux/Windows no es ejecutable en z/OS.
