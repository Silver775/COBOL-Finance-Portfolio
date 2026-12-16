# Adaptación a IBM z/OS — PAYGUARD

El programa y los JCL incluidos son una referencia de portfolio; no se han compilado ni ejecutado en IBM z/OS. La versión local está orientada a GnuCOBOL y utiliza ficheros `LINE SEQUENTIAL` asignados a rutas del sistema de archivos.

## Adaptaciones necesarias

Antes de compilar con IBM Enterprise COBOL:

1. Cambia las asignaciones `ASSIGN TO "data/payments.dat"` y `ASSIGN TO "output/payment_screening.dat"` por los nombres DD acordados en la instalación, por ejemplo `INPUTDD` y `OUTPUTDD`.
2. Revisa la organización de ficheros. `LINE SEQUENTIAL` y el tratamiento de terminadores de línea de GnuCOBOL no deben darse por equivalentes a datasets `FB`/`VB` de z/OS. Define el formato físico, `RECFM`, `LRECL` y la conversión de registros delimitados según el estándar local.
3. Revisa las opciones de compilación, el `PROC` `IGYWCL`, los datasets de carga y las convenciones de nombres.
4. Verifica los límites de almacenamiento y el uso de elementos `COMP`/`COMP-5` en la versión concreta de Enterprise COBOL.

## JCL

`compile.jcl` es una plantilla que asume la disponibilidad del procedimiento `IGYWCL`. `run.jcl` muestra los DD lógicos `INPUTDD` y `OUTPUTDD` que deben coincidir con las asignaciones realizadas en el fuente adaptado. Los nombres `TUHLQ` son marcadores y deben sustituirse.

La plantilla de ejecución usa datasets secuenciales de longitud fija como punto de partida; no debe utilizarse sin adaptar el programa y el formato de los registros. La salida requiere una longitud suficiente para el registro de resultado definido en el fuente.

## Validación

No se proporciona un módulo de carga z/OS ni se afirma compatibilidad binaria. La validación requiere Enterprise COBOL, binder/link-edit, datasets de prueba y ejecución en una instalación IBM. El ejecutable Linux generado por GnuCOBOL no es ejecutable en z/OS.
