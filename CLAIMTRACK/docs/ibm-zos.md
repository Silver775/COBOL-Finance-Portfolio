# Adaptación a IBM z/OS — CLAIMTRACK

## Estado de compatibilidad

El fuente entregado está preparado para GnuCOBOL en GNU/Linux. Sus asignaciones `ASSIGN TO "data/claims.dat"` y `ASSIGN TO "output/claims_status.dat"` son específicas del entorno de ejemplo y **no corresponden directamente a los DD names del JCL**.

Antes de compilar en IBM Enterprise COBOL:

1. Cambia las asignaciones del `SELECT` para usar los nombres DD elegidos, por ejemplo `CLAIMIN` y `CLAIMOUT`.
2. Revisa la sintaxis de formato libre y selecciona `SOURCEFORMAT(FREE)` en las opciones del compilador, si procede en la versión instalada.
3. Alinea los atributos de los datasets con los `FD`: entrada de 512 bytes y salida de 256 bytes en el ejemplo.
4. Comprueba el comportamiento de `LINE SEQUENTIAL`, que no es una organización de fichero portable de la misma forma en todos los compiladores/plataformas. En z/OS puede ser necesario adaptar la lectura/escritura a registros secuenciales FB o VB.
5. Ajusta librerías, PROC, opciones, nombres HLQ, espacio, retención y seguridad a los estándares de la instalación.

## JCL

- `jcl/compile.jcl`: plantilla para el PROC `IGYWCL`. El miembro fuente debe estar en el dataset indicado y el PROC debe existir en la instalación.
- `jcl/run.jcl`: plantilla de ejecución con DD names `CLAIMIN` y `CLAIMOUT`, que requieren la adaptación del `SELECT` descrita arriba.

La entrada de ejemplo usa registros delimitados por `|`. La salida tiene una cabecera y registros de longitud máxima 256. Si se usa FB, los atributos reales del dataset deben concordar con la longitud declarada y con el tratamiento de espacios de la aplicación.

## Validación pendiente

No se ha compilado este fuente con IBM Enterprise COBOL ni se ha ejecutado el JCL en z/OS. Estos miembros son ejemplos de adaptación, no trabajos certificados.
