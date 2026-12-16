# Changelog — LOANSCH

## 1.0.0 — versión inicial

- Primera versión del generador de calendarios de amortización de préstamos por el sistema de cuota constante (amortización francesa).
- Cálculo en céntimos con aritmética entera exacta y redondeo half-up del interés mensual.
- Búsqueda binaria de la cuota mensual entera mínima que amortiza el préstamo dentro del plazo; última cuota ajustada al saldo pendiente.
- Tres ficheros de salida: calendario por cuota (`output/loan_schedules.dat`), resumen por préstamo (`output/loan_summary.dat`) y rechazos (`output/rejected_loans.dat`).
- Validación de estructura (cuatro campos), identificador, principal, tipo anual en puntos básicos y plazo entre 1 y 360 meses.
- Códigos de retorno `0`, `4` y `12`; control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
