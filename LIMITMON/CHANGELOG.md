# Changelog — LIMITMON

## 1.0.0 — versión inicial

- Primera versión del monitor de límites de crédito y exposición por cliente con agregación de exposiciones en divisas y conversión a euros.
- Tablas internas `OCCURS`: hasta 50 divisas con tipo de cambio y hasta 200 clientes con límite y exposición acumulada.
- Conversión a céntimos de euro con aritmética entera y redondeo half-up; cálculo de utilización en puntos básicos con redondeo half-up.
- Clasificación `OVER_LIMIT` / `WITHIN_LIMIT` por cliente y agregación de exposiciones en el orden de carga de clientes.
- Ficheros de salida `output/limit_utilization.dat` y `output/rejected_records.dat`; rechazos identificados por `SOURCE|KEY|REASON`.
- Validación de estructura, divisas, tipos de cambio, identificadores, grados de riesgo, límites e importes; detección de duplicados y de desbordamiento de capacidad.
- Códigos de retorno `0`, `4`, `8` (capacidad) y `12` (errores de fichero); control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
