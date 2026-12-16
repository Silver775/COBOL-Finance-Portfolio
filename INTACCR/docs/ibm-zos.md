# Adaptación a IBM z/OS — INTACCR

El fuente utiliza formato libre, asignación de ficheros por ruta de GnuCOBOL (`ASSIGN TO "ruta"`) y aritmética binaria `COMP-5`. Nada de esto se ha compilado ni ejecutado en IBM z/OS; las notas y plantillas JCL son orientativas y requieren adaptación y prueba en la instalación concreta.

## Cambios de asignación

En `src/INTACCR.cbl`, sustituye cada `ASSIGN TO "..."` por un nombre lógico DD:

| Fichero lógico | DD propuesto | Uso |
|---|---|---|
| `PROCESS-DATE-FILE` | `PROCDD` | Fecha de proceso `YYYYMMDD` |
| `ACCOUNT-FILE` | `ACCDD` | Lote de cuentas |
| `POSTING-FILE` | `POSTDD` | Postings de intereses |
| `REJECT-FILE` | `REJDD` | Cuentas rechazadas |

En el JCL de ejecución (`jcl/run.jcl`) se declara un DD por fichero. Los registros de este prototipo son líneas de texto de hasta 512 caracteres (`ORGANIZATION IS LINE SEQUENTIAL`), por lo que en z/OS conviene usar `RECFM=FB` con `LRECL` coherente (512 o el tamaño que fije la instalación) y revisar si el formato de línea secuencial de GnuCOBOL necesita conversión a fichero secuencial o particionado con delimitadores.

## Compilación

El miembro `jcl/compile.jcl` muestra una plantilla basada en el procedimiento IBM `IGYWCL`. Ajusta nombres de datasets, librerías y opciones a los estándares de la instalación; la disponibilidad del PROC y de sus pasos depende del entorno. El programa usa `FUNCTION INTEGER-OF-DATE`, `FUNCTION MOD`, `FUNCTION NUMVAL`, `FUNCTION TRIM`, `FUNCTION UPPER-CASE` y `FUNCTION LENGTH`; conviene confirmar que la versión de Enterprise COBOL instalada soporta todas ellas y que la semántica de `COMP-5` o su sustituto (`COMP` con tamaño explícito) reproduce los rangos esperados. Los importes máximos del cálculo requieren al menos enteros binarios de 64 bits; en Enterprise COBOL puede ser necesario usar `PIC S9(18) COMP` y revisar el truncamiento y el redondeo de `COMPUTE`.

## Ejecución

`jcl/run.jcl` declara `PROCDD`, `ACCDD`, `POSTDD` y `REJDD`. Asigna los ficheros de salida con `DISP=(NEW,CATLG,DELETE)` o la política de retención que corresponda. El programa comprueba `FILE STATUS` en apertura, lectura, escritura y cierre; en Enterprise COBOL los códigos devueltos y el tratamiento de errores deben probarse en la instalación concreta. `data/process_date.dat` y `data/accrual_accounts.dat` son ficheros de ejemplo ficticios que habría que cargar en datasets con el mismo formato.

## Comportamiento y códigos de retorno

El programa devuelve `0` si no hay cuentas rechazadas, `4` si hay alguna cuenta rechazada y `12` ante errores de fichero o fecha de proceso inválida. La forma de exponer `RETURN-CODE` al JCL depende del entorno; verifica cómo se propaga en tu instalación.

> No se ha generado un módulo de carga z/OS: requiere Enterprise COBOL, binder/link-edit y una instalación IBM. El binario Linux/Windows no es ejecutable en z/OS.
