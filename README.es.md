# Portfolio COBOL Financiero

**[English version](README.md)**

Portfolio de pequeñas aplicaciones batch en COBOL inspiradas en problemas operativos de banca y procesamiento de pagos. Cada proyecto incluye código fuente, datos ficticios, scripts de compilación y ejecución, pruebas de integración y documentación técnica en español e inglés.

## Proyectos

| Proyecto | Objetivo | Documentación |
|---|---|---|
| BANKRECON | Conciliación de extracto bancario y libro interno | [ES](BANKRECON/README.md) · [EN](BANKRECON/README.en.md) |
| PAYGUARD | Detección de pagos duplicados y reintentos | [ES](PAYGUARD/README.md) · [EN](PAYGUARD/README.en.md) |
| CLAIMTRACK | Seguimiento de reclamaciones y contracargos | [ES](CLAIMTRACK/README.md) · [EN](CLAIMTRACK/README.en.md) |
| SEPACHECK | Prevalidación de órdenes de pago SEPA | [ES](SEPACHECK/README.md) · [EN](SEPACHECK/README.en.md) |
| INTACCR | Devengo diario de intereses con convenciones de días | [ES](INTACCR/README.md) · [EN](INTACCR/README.en.md) |
| LOANSCH | Generador de calendarios de amortización de préstamos | [ES](LOANSCH/README.md) · [EN](LOANSCH/README.en.md) |
| LIMITMON | Monitorización de límites de crédito y exposición con divisas | [ES](LIMITMON/README.md) · [EN](LIMITMON/README.en.md) |
| STLMTNET | Neteo de obligaciones de pago por contraparte y divisa | [ES](STLMTNET/README.md) · [EN](STLMTNET/README.en.md) |
| TAXWITH | Retención fiscal sobre pagos de rentas | [ES](TAXWITH/README.md) · [EN](TAXWITH/README.en.md) |
| ARAGING | Antigüedad de saldos pendientes por cliente | [ES](ARAGING/README.md) · [EN](ARAGING/README.en.md) |
| FEEBILL | Facturación mensual de comisiones de cuentas | [ES](FEEBILL/README.md) · [EN](FEEBILL/README.en.md) |
| ECLPROV | Provisión de pérdida crediticia esperada por etapa de riesgo | [ES](ECLPROV/README.md) · [EN](ECLPROV/README.en.md) |
| CASHFLOW | Previsión de liquidez y saldo acumulado por cuenta | [ES](CASHFLOW/README.md) · [EN](CASHFLOW/README.en.md) |

## Compilación y pruebas

Requiere [GnuCOBOL](https://gnucobol.sourceforge.io/) 3.x (`cobc` en `PATH`) y Bash. Desde la raíz del repositorio:

```bash
./build-all.sh
```

El script compila las trece aplicaciones y ejecuta sus suites de pruebas de integración. Para trabajar con un solo proyecto:

```bash
cd SEPACHECK
./build.sh
make test
```

Cada directorio de proyecto incluye su propio `Makefile` (`make build`, `make run`, `make test`, `make clean`), `build.sh`, `run.sh`, datos de ejemplo y pruebas. Las rutas de entrada y salida son relativas al directorio del proyecto, por lo que los programas deben ejecutarse desde ese directorio o mediante los scripts incluidos.

## GitHub Actions

Hay un workflow dedicado por aplicación que compila y prueba el proyecto en Ubuntu cuando cambian sus archivos o una pull request le afecta:

- `.github/workflows/cobol-build.yml` — BANKRECON
- `.github/workflows/payguard-build.yml` — PAYGUARD
- `.github/workflows/claimtrack-build.yml` — CLAIMTRACK
- `.github/workflows/sepacheck-build.yml` — SEPACHECK
- `.github/workflows/intaccr-build.yml` — INTACCR
- `.github/workflows/loansch-build.yml` — LOANSCH
- `.github/workflows/limitmon-build.yml` — LIMITMON
- `.github/workflows/stlmtnet-build.yml` — STLMTNET
- `.github/workflows/taxwith-build.yml` — TAXWITH
- `.github/workflows/araging-build.yml` — ARAGING
- `.github/workflows/feebill-build.yml` — FEEBILL
- `.github/workflows/eclprov-build.yml` — ECLPROV
- `.github/workflows/cashflow-build.yml` — CASHFLOW

Si la ejecución termina correctamente, se publica el ejecutable Linux correspondiente como artefacto. Un ejecutable Linux generado por GnuCOBOL no es un módulo de carga z/OS ni es portable entre plataformas.

## Notas de plataforma

El destino ejecutable actual es GNU/Linux con GnuCOBOL. IBM z/OS requiere IBM Enterprise COBOL, asignaciones de ficheros específicas de la instalación, JCL adaptado y una organización de datasets alineada con cada programa. Los miembros JCL incluidos son plantillas orientativas, no trabajos verificados para producción. No se declara haber compilado ni ejecutado en z/OS.

## Aviso

Todos los datos de ejemplo son ficticios. Estos proyectos son demostraciones educativas para portfolio, no sistemas bancarios, de pagos, detección de fraude o cumplimiento listos para producción. Consulta las limitaciones de cada proyecto antes de utilizarlo.

## Licencia

MIT. Consulta [LICENSE](LICENSE).
