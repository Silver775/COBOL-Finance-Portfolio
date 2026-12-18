# Changelog — TAXWITH

## 1.0.0 — versión inicial

- Primera versión del programa de retención fiscal sobre pagos de dividendos, intereses y royalties.
- Carga de `data/withholding_rates.dat` con tasas estatutarias por tipo de renta y residencia, validación de líneas, detección de claves duplicadas y errores fatales con código `12`.
- Validación de pagos (seis campos), identificador, beneficiario, tipo de renta, bruto, residencia y tasa de tratado.
- Aplicación de tasa estatutaria o de tratado para no residentes, con límite en la tasa estatutaria y motivo `NO_RATE_CONFIGURED`.
- Cálculo en céntimos y puntos básicos con aritmética entera y redondeo half-up; neto como bruto menos retención.
- Detección de identificadores duplicados y límite de 500 pagos aceptados con motivo `CAPACITY_EXCEEDED` y código `8`.
- Ficheros de salida `output/withholding_postings.dat` y `output/rejected_payments.dat` con cabecera y motivos de rechazo estables.
- Códigos de retorno `0`, `4`, `8` y `12`; control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
