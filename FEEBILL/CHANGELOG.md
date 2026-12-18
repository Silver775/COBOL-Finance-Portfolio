# Changelog — FEEBILL

## 1.0.0 — versión inicial

- Primera versión del programa de facturación mensual de comisiones de cuentas a partir de un catálogo de planes tarifarios.
- Carga y validación de `data/fee_plans.dat` (máximo 20 planes); línea inválida, plan duplicado o exceso de planes detienen la ejecución con código `12`.
- Validación de cuentas (seis campos), identificador, cliente, plan, saldo medio de 12 dígitos, número de transacciones de 4 dígitos y estado `ACTIVE`/`INACTIVE`.
- Cálculo de cuota base, uso por transacciones excedentes, tope máximo y exención por saldo medio mínimo con código `MIN_BALANCE`/`NONE`.
- Detección de cuentas duplicadas y rechazo de cuentas inactivas o con plan inexistente.
- Límite de 500 cuentas aceptadas en la tabla de duplicados con motivo `CAPACITY_EXCEEDED` y código `8`.
- Ficheros de salida `output/fee_postings.dat` y `output/rejected_accounts.dat` con cabecera y motivos de rechazo estables.
- Códigos de retorno `0`, `4`, `8` y `12`; control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
