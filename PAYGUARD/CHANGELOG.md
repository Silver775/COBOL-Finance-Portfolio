# Changelog — PAYGUARD

## 1.1.1 — Verificación local y portabilidad

- Compilación y pruebas verificadas localmente con GnuCOBOL 3.2.0 (build MSYS2 de 64 bits); no se afirma validación en IBM z/OS.
- Build y Makefile con `-Wextra` y sin avisos de terminadores/obsoletos.
- Los scripts de build, ejecución y pruebas se invocan explícitamente con `bash` para no depender del bit de ejecución.
- Documentación y datos de ejemplo sin cambios funcionales.

## 1.1.0 — revisión de robustez

- Añadida validación de estructura, campos obligatorios, longitud real de cada campo, importe y estado.
- Añadido control de `FILE STATUS` para apertura, lectura, escritura y cierre.
- Diferenciados los resultados de negocio y los errores de ejecución mediante códigos de retorno.
- Definido el límite de 3.000 claves únicas y el resultado `TABLE_FULL`.
- Añadidas pruebas de integración reproducibles y objetivos `make test`.
- Añadida documentación en inglés, ampliada la documentación española y revisadas las notas z/OS.
- Añadido workflow independiente de GitHub Actions para PAYGUARD.
