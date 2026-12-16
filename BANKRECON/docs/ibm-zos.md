# Portabilidad a IBM z/OS — BANKRECON

## Estado real

La versión incluida en este repositorio está orientada a GnuCOBOL sobre Linux/UNIX. Utiliza asignaciones por ruta (`data/...`, `output/...`) y `ORGANIZATION IS LINE SEQUENTIAL`. No se ha compilado con IBM Enterprise COBOL ni se ha ejecutado en z/OS. Por tanto, no debe describirse como una versión IBM validada.

## Adaptaciones necesarias

1. Cambiar las asignaciones de `FILE-CONTROL` a los DD names acordados para la instalación (`BANKIN`, `COREIN`, `REPOUT`, por ejemplo), siguiendo la sintaxis admitida por la versión de Enterprise COBOL.
2. Revisar la organización de ficheros. La entrada secuencial de texto puede requerir una representación física y una configuración `RECFM/LRECL` distintas de `LINE SEQUENTIAL`.
3. Ajustar los `FD` y las longitudes de registro a los datasets reales. El programa actual espera líneas de hasta 256 bytes y produce líneas de informe de hasta 512 bytes.
4. Revisar las directivas de formato fuente, funciones intrínsecas, `EXIT PARAGRAPH`, `UNSTRING ... ON OVERFLOW` y el tratamiento de `FILE STATUS` con el compilador concreto.
5. Compilar con Enterprise COBOL, ejecutar el binder/link-edit y revisar todos los listados y mensajes.
6. Ejecutar los casos de prueba equivalentes con datasets de prueba y comparar los resultados con la salida GnuCOBOL.

## JCL

`jcl/compile.jcl` y `jcl/run.jcl` son plantillas orientativas. Sustituye `TUHLQ`, librerías, procedimiento de compilación, atributos de datasets y nombres de DD. El JCL de ejecución muestra los DD previstos para una futura adaptación; el fuente actual todavía no los consume porque sus asignaciones son rutas literales.

Un binario compilado con GnuCOBOL para Linux no se ejecuta en z/OS. La portabilidad requiere recompilar el fuente adaptado en el entorno IBM.
