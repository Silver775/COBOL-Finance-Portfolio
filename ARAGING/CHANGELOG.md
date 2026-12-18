# Changelog — ARAGING

## 1.0.0 — versión inicial

- Primera versión del programa de clasificación de facturas pendientes por antigüedad y agregación por cliente.
- Lectura y validación de la fecha de proceso (`YYYYMMDD`); fichero ausente, vacío o fecha inválida detienen la ejecución con código `12`.
- Validación de facturas (cuatro campos), identificador, cliente, fecha de vencimiento real y saldo pendiente de 12 dígitos mayor que cero.
- Cálculo de días vencidos con fechas naturales y tramos `CURRENT`, `1-30`, `31-60`, `61-90` y `OVER_90`.
- Agregación por cliente en orden de primera aparición con cinco tramos, total y número de facturas.
- Detección de identificadores de factura duplicados y límites de tabla (100 clientes y 500 facturas aceptadas) con motivo `CAPACITY_EXCEEDED` y código `8`.
- Ficheros de salida `output/aging_by_customer.dat` y `output/rejected_invoices.dat` con cabecera y motivos de rechazo estables.
- Códigos de retorno `0`, `4`, `8` y `12`; control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
