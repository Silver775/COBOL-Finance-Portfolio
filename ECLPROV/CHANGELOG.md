# Changelog — ECLPROV

## 1.0.0 — versión inicial

- Primera versión del programa de cálculo de provisión de pérdida crediticia esperada por etapa de riesgo.
- Carga y validación de `data/ecl_parameters.dat` con PD y LGD en puntos básicos para las etapas 1, 2 y 3; línea inválida o etapa duplicada detienen la ejecución con código `12`.
- Validación de préstamos (cinco campos), identificador, cliente, días vencidos de 4 dígitos, EAD de 12 dígitos mayor que cero y colateral de 12 dígitos.
- Clasificación en etapa 1 (0 días), etapa 2 (1 a 89 días) y etapa 3 (90 días o más).
- Cálculo de exposición no cubierta como máximo entre EAD menos colateral y cero.
- Cálculo de provisión mediante PD y LGD de la etapa con aritmética entera en céntimos.
- Detección de préstamos duplicados, rechazo por etapa sin parámetro configurado (`STAGE_NOT_CONFIGURED`) y límite de 500 préstamos aceptados (`CAPACITY_EXCEEDED`, código `8`).
- Ficheros de salida `output/ecl_provisions.dat` y `output/rejected_loans.dat` con cabecera y motivos de rechazo estables.
- Códigos de retorno `0`, `4`, `8` y `12`; control de `FILE STATUS` en apertura, lectura, escritura y cierre.
- Scripts `build.sh`, `run.sh`, `Makefile`, pruebas de integración en directorio temporal, datos de ejemplo ficticios, documentación ES/EN, plantillas JCL y workflow de GitHub Actions.
- Verificado localmente con GnuCOBOL 3.2.0 en Windows (Bash de MSYS2), sin avisos de compilación y con las pruebas en verde. No verificado en IBM z/OS ni en producción.
