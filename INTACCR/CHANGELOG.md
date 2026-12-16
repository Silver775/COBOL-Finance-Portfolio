# Changelog — INTACCR

## 1.0.0 — versión inicial

- Primera versión del programa de devengo diario de intereses para cuentas `DEPOSIT` y `LOAN`.
- Convenciones de cómputo de días `ACT/360`, `ACT/365` y `30E/360`.
- Cálculo en céntimos y puntos básicos con aritmética entera y redondeo half-up.
- Fecha de proceso en `data/process_date.dat`; una fecha ausente, vacía o inválida detiene el proceso con código `12`.
- Validación de estructura (seis campos), identificador, producto, principal, tipo, convención, fecha y periodo máximo de 366 días.
- Ficheros de salida `output/accrual_postings.dat` y `output/rejected_accounts.dat` con cabecera y motivos de rechazo estables.
- Códigos de retorno `0`, `4` y `12`; control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
