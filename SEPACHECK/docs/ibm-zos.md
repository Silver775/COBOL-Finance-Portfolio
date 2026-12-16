# Adaptación a IBM z/OS — SEPACHECK

El fuente utiliza formato libre y construcciones COBOL habituales. La asignación de ficheros de GnuCOBOL (`ASSIGN TO "ruta"`) es específica de esta distribución y **debe adaptarse a nombres DD de z/OS** antes de compilar en Enterprise COBOL.

## Cambios de asignación

En `src/SEPACHECK.cbl`, sustituye cada `ASSIGN TO "..."` por un nombre lógico DD, por ejemplo `INPUTDD` (entrada), `VALIDDD` (órdenes válidas) y `REJECTDD` (órdenes rechazadas). En el JCL de ejecución define esos DD con `DSN=...`, `DISP=...`, `RECFM=FB` o `VB` y un `LRECL` coherente con el registro del programa. Los ficheros de este prototipo son registros de texto delimitados por `|`; el programa lee registros de hasta 256 caracteres y escribe líneas de resultado de hasta 512 caracteres, por lo que el `LRECL` debe ser al menos ese tamaño o adaptarse a la conversión de registros.

## Compilación

El miembro `jcl/compile.jcl` muestra una plantilla basada en el procedimiento IBM `IGYWCL`. Ajusta los nombres de datasets, librerías y opciones a los estándares de tu instalación. La disponibilidad del PROC y los nombres de sus pasos dependen de la instalación.

## Ejecución

El miembro `jcl/run.jcl` es una plantilla: declara un DD por cada fichero lógico de `FILE-CONTROL` (`INPUTDD`, `VALIDDD` y `REJECTDD`). Asigna los ficheros de salida con `DISP=(NEW,CATLG,DELETE)` o la política de retención que corresponda. Revisa el estado de los ficheros en `FILE STATUS`; en Enterprise COBOL los códigos devueltos y el tratamiento de errores deben probarse en la instalación concreta.

## Comportamiento y códigos de retorno

El programa devuelve `0` si no hay órdenes rechazadas, `4` si hay alguna orden rechazada y `12` ante errores de fichero. La forma de exponer `RETURN-CODE` al JCL depende del entorno; verifica cómo se propaga en tu instalación.

> No se ha generado un módulo de carga z/OS: requiere Enterprise COBOL, binder/link-edit y una instalación IBM. El binario Linux no es ejecutable en z/OS.
