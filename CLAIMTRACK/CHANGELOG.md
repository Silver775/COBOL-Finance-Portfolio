# Changelog — CLAIMTRACK

## 1.1.0 — revisión de robustez y corrección

- Corregido el nombre de la variable de clasificación: `CLASSIFICATION` es una palabra reservada de COBOL y provocaba errores de compilación en GnuCOBOL. Ahora se usa `WS-CLASSIFICATION`.
- Corregido el informe de registros inválidos: se extraen los identificadores antes de validar la estructura y se escriben recortados a la longitud de la columna (20 y 24 caracteres) para que las filas rechazadas sean trazables.
- Corregido el campo `REASON`: en registros inválidos contiene siempre el diagnóstico de validación (`EXPECTED_6_FIELDS`, `TOO_MANY_FIELDS`, `FIELD_LENGTH_OR_EMPTY`, `INVALID_STATUS`, `INVALID_OPEN_DATE`, `INVALID_DUE_DATE`, `DUE_BEFORE_OPEN`); en registros válidos conserva el `REASON_CODE` de entrada.
- Recortados los espacios de relleno de los campos de texto al construir el informe.
- Eliminado un desplazamiento de longitudes que podía truncar el diagnóstico de validación.
- Validación de estructura: exactamente seis campos delimitados por `|`, incluyendo detección de campos extra.
- Validación de fechas reales, años bisiestos y límite inferior del calendario admitido.
- Tratamiento de errores de apertura, lectura, escritura y cierre mediante `FILE STATUS`.
- Pruebas de integración ampliadas para comprobar motivos de rechazo, trazabilidad de identificadores largos y fichero vacío; datos de entrada restaurados tras la ejecución.
- Añadidos README en español e inglés, documentación funcional, notas z/OS/JCL y workflow de GitHub Actions.
- Compilado y probado localmente con GnuCOBOL 3.2.0 (build MSYS2 de 64 bits); la ejecución en IBM z/OS no está validada.
