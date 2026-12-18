# Changelog — STLMTNET

## 1.0.0 — versión inicial

- Primera versión del programa de neteo de obligaciones de pago por contraparte y divisa.
- Validación de estructura (cinco campos), identificador de obligación, contraparte, divisa, dirección y importe.
- Acumulación de lados `RECEIVE` y `PAY` por pareja contraparte/divisa y cálculo de la posición neta (`RECEIVE`, `PAY` o `FLAT`).
- Detección de identificadores de obligación duplicados y límites de tabla con motivo `CAPACITY_EXCEEDED`.
- Ficheros de salida `output/net_positions.dat` y `output/rejected_obligations.dat` con cabecera y motivos de rechazo estables.
- Códigos de retorno `0`, `4`, `8` y `12`; control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
