# COBOL Finance Portfolio

**[Versión en español](README.es.md)**

Portfolio of small COBOL batch applications inspired by operational problems in banking and payment processing. Each project includes source code, fictional sample data, build/run scripts, integration tests, and technical documentation in Spanish and English.

## Projects

| Project | Purpose | Documentation |
|---|---|---|
| BANKRECON | Bank statement and internal ledger reconciliation | [ES](BANKRECON/README.md) · [EN](BANKRECON/README.en.md) |
| PAYGUARD | Duplicate payment and retry detection | [ES](PAYGUARD/README.md) · [EN](PAYGUARD/README.en.md) |
| CLAIMTRACK | Claims and chargeback tracking | [ES](CLAIMTRACK/README.md) · [EN](CLAIMTRACK/README.en.md) |
| SEPACHECK | SEPA payment order pre-validation | [ES](SEPACHECK/README.md) · [EN](SEPACHECK/README.en.md) |
| INTACCR | Daily interest accrual with day-count conventions | [ES](INTACCR/README.md) · [EN](INTACCR/README.en.md) |
| LOANSCH | Loan amortization schedule generator | [ES](LOANSCH/README.md) · [EN](LOANSCH/README.en.md) |
| LIMITMON | Credit-limit and FX exposure monitoring | [ES](LIMITMON/README.md) · [EN](LIMITMON/README.en.md) |
| STLMTNET | Payment-obligation netting by counterparty and currency | [ES](STLMTNET/README.md) · [EN](STLMTNET/README.en.md) |
| TAXWITH | Withholding tax on income payments | [ES](TAXWITH/README.md) · [EN](TAXWITH/README.en.md) |
| ARAGING | Accounts receivable aging by customer | [ES](ARAGING/README.md) · [EN](ARAGING/README.en.md) |
| FEEBILL | Monthly account fee billing | [ES](FEEBILL/README.md) · [EN](FEEBILL/README.en.md) |
| ECLPROV | Expected credit loss provisioning by risk stage | [ES](ECLPROV/README.md) · [EN](ECLPROV/README.en.md) |
| CASHFLOW | Liquidity forecast and running balance by account | [ES](CASHFLOW/README.md) · [EN](CASHFLOW/README.en.md) |

## Build and test

Requires [GnuCOBOL](https://gnucobol.sourceforge.io/) 3.x (`cobc` on `PATH`) and Bash. From the repository root:

```bash
./build-all.sh
```

This compiles all thirteen applications and runs their integration test suites. To work on a single project:

```bash
cd SEPACHECK
./build.sh
make test
```

Each project directory also contains its own `Makefile` (`make build`, `make run`, `make test`, `make clean`), `build.sh`, `run.sh`, sample data, and tests. Input and output paths are relative to the project directory, so run the programs from that directory or use the supplied scripts.

## GitHub Actions

Dedicated workflows compile and test each application on Ubuntu when its project files change or a pull request affects them:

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

Successful runs upload the corresponding Linux executable as a workflow artifact. A Linux executable produced by GnuCOBOL is not a z/OS load module and is not portable across platforms.

## Platform notes

The current executable target is GNU/Linux with GnuCOBOL. IBM z/OS requires IBM Enterprise COBOL, site-specific file assignments, adapted JCL, and a dataset layout aligned with each program. The included JCL members are illustrative templates, not verified production jobs. No z/OS compilation or execution is claimed.

## Disclaimer

All sample data is fictional. These projects are educational portfolio demonstrations, not production banking, payment, fraud-detection, or compliance systems. Review each project's limitations before use.

## License

MIT. See [LICENSE](LICENSE).
