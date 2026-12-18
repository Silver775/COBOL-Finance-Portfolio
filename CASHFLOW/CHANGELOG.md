# Changelog — CASHFLOW

## 1.0.0 — versión inicial

- Primera versión del programa de previsión de liquidez y saldo acumulado por cuenta a partir de saldos iniciales y movimientos de caja.
- Lectura y validación de la fecha de proceso (`YYYYMMDD`); fichero ausente, vacío o fecha inválida detienen la ejecución con código `12`.
- Carga y validación de `data/opening_balances.dat` (máximo 100 cuentas) con identificador único, divisa de tres letras y saldo inicial de 12 dígitos.
- Validación de movimientos (seis campos): identificador, cuenta, divisa, fecha valor real no anterior a proceso, dirección `IN`/`OUT` e importe de 12 dígitos mayor que cero.
- Comprobación de cuenta existente y coincidencia de divisa entre movimiento y cuenta.
- Detección de movimientos duplicados y límite de 500 movimientos aceptados (`CAPACITY_EXCEEDED`, código `8`).
- Acumulación de saldos en orden de fichero, estado `OK`/`OVERDRAFT`, valor absoluto del saldo en descubierto y resumen de cuentas en descubierto.
- Ficheros de salida `output/cashflow_projection.dat` y `output/rejected_items.dat` con cabecera y motivos de rechazo estables.
- Códigos de retorno `0`, `4`, `8` y `12`; control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
