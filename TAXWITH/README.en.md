# TAXWITH

**[Leer la documentación en español](README.md)**

**Withholding tax on income payments with statutory and treaty rates**

TAXWITH processes a batch of fictional dividend, interest, and royalty payments, loads a statutory rate table by income type and residency, optionally applies a treaty rate to non-residents, and computes withholding using exact integer arithmetic with half-up rounding. It separates valid from rejected payments with stable reason codes.

> Educational portfolio project. It does not file tax returns, remit taxes, or claim validation for production tax processing or IBM z/OS.

## Features

- Loads `data/withholding_rates.dat` with rates per `(INCOME_TYPE, RESIDENCY)`; a malformed line, duplicate key, or more than 20 entries stops the run with code `12`.
- Requires exactly six pipe-delimited fields per payment.
- Validates `PAYMENT_ID` (1 to 16 characters, no spaces), `PAYEE_ID` (1 to 12 characters, no spaces), income type (`DIVIDEND`, `INTEREST`, or `ROYALTY`), a 12-digit positive gross amount in cents, residency (`DOMESTIC` or `NON_RESIDENT`), and a 5-digit treaty rate (`00000` to `10000`).
- Normalizes income type and residency to uppercase.
- Applies the statutory rate or, for non-residents with a treaty rate, the treaty rate when it does not exceed the statutory rate.
- Computes half-up withholding with exact integer arithmetic and net as gross minus withholding.
- Rejects treaty rates applied to domestic payments, combinations without a configured rate, and treaty rates above the statutory rate.
- Detects duplicate payment identifiers among accepted payments.
- Checks file status on open, read, write, and close.
- Returns differentiated exit codes: `0`, `4`, `8`, and `12`.

## Requirements and execution

Requires GNU/Linux (or a Bash environment with GnuCOBOL), Bash, and [GnuCOBOL](https://gnucobol.sourceforge.io/) (`cobc`). From this directory:

```bash
./build.sh
./run.sh
```

The following Make targets are also available:

```bash
make build
make run
make test
make clean
```

`make test` builds the program and runs integration tests. Tests use a temporary working directory and do not alter the repository's sample data.

With the supplied sample data (4 valid payments and 1 rejected), `./run.sh` exits with code `4`, total withholding of 2,850,005 cents, and total net of 14,150,025 cents.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production tax environment has been tested.

## Input formats

### Rate table

`data/withholding_rates.dat` is headerless pipe-delimited text with three fields per line (`INCOME_TYPE|RESIDENCY|RATE_BPS`). Blank lines are ignored. Rates are in basis points (`01500` = 15.00%). Duplicate keys are not allowed.

### Payments

`data/income_payments.dat` is headerless pipe-delimited text with exactly six fields per line:

```text
PAYMENT_ID|PAYEE_ID|INCOME_TYPE|GROSS_CENTS|RESIDENCY|TREATY_RATE_BPS
```

| Field | Length / format | Rule |
|---|---|---|
| `PAYMENT_ID` | 1 to 16 | Required, no embedded spaces; unique among accepted payments |
| `PAYEE_ID` | 1 to 12 | Required, no embedded spaces |
| `INCOME_TYPE` | `DIVIDEND`, `INTEREST`, or `ROYALTY` | Maximum length 10; normalized to uppercase |
| `GROSS_CENTS` | Exactly 12 digits | Greater than zero; gross amount in cents |
| `RESIDENCY` | `DOMESTIC` or `NON_RESIDENT` | Maximum length 12; normalized to uppercase |
| `TREATY_RATE_BPS` | Exactly 5 digits | Between `00000` and `10000`; `00000` means no treaty rate |

Input lines are read into 512-character records; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. In the rejected file, `PAYMENT_ID` is trimmed and truncated to 16 characters when the original value was longer.

## Calculation and output

- For `DOMESTIC`, the treaty rate must be `00000` and the statutory rate applies.
- For `NON_RESIDENT`, a treaty rate greater than zero replaces the statutory rate when it does not exceed it; otherwise the payment is rejected with `TREATY_RATE_EXCEEDS_STATUTORY`. With `00000`, the statutory rate applies.
- With no entry for the `(INCOME_TYPE, RESIDENCY)` pair, the payment is rejected with `NO_RATE_CONFIGURED`.

```text
tax_cents = (gross_cents × effective_rate_bps + 5000) / 10000
net_cents = gross_cents − tax_cents
```

Division is integer division; adding `5000` implements half-up rounding without floating point.

`output/withholding_postings.dat` contains a header and one row per valid payment:

```text
PAYMENT_ID|PAYEE_ID|INCOME_TYPE|GROSS_CENTS|RESIDENCY|RATE_BPS|TAX_CENTS|NET_CENTS
```

`GROSS_CENTS` (12 digits), `RATE_BPS` (5 digits), `TAX_CENTS` (14 digits), and `NET_CENTS` (14 digits) are left zero-padded. `RATE_BPS` is the effective applied rate. `output/rejected_payments.dat` contains `PAYMENT_ID|REASON`.

## Rejection reasons

Validation order determines the first reported reason:

1. `EMPTY_RECORD`: blank line.
2. `EXPECTED_6_FIELDS`: number of separators other than 5 or more than six fields.
3. `PAYMENT_ID_REQUIRED`, `PAYMENT_ID_TOO_LONG`, `PAYMENT_ID_CONTAINS_SPACES`.
4. `PAYEE_ID_REQUIRED`, `PAYEE_ID_TOO_LONG`, `PAYEE_ID_CONTAINS_SPACES`.
5. `INVALID_INCOME_TYPE`.
6. `GROSS_MUST_BE_12_DIGITS`, `GROSS_MUST_BE_POSITIVE`.
7. `INVALID_RESIDENCY`.
8. `TREATY_RATE_MUST_BE_5_DIGITS`, `TREATY_RATE_OUT_OF_RANGE` (greater than `10000`).
9. `TREATY_NOT_APPLICABLE`: `DOMESTIC` payment with a non-zero treaty rate.
10. `NO_RATE_CONFIGURED`: no statutory rate for the combination.
11. `TREATY_RATE_EXCEEDS_STATUTORY`: non-resident treaty rate above the statutory rate.
12. `DUPLICATE_PAYMENT_ID`: identifier already accepted in an earlier row.
13. `CAPACITY_EXCEEDED`: limit of 500 accepted payments.

## Table limits and return codes

- Rate table: maximum 20 entries without duplicate keys; an overflow or malformed line is a fatal error (`12`).
- Accepted-payment table: maximum 500. When exceeded, the affected row is rejected with `CAPACITY_EXCEEDED` and the run ends with code `8` (unless a fatal file or rate-table error takes precedence with `12`).

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejected payments or table overflow |
| `4` | Batch processed with one or more rejected payments |
| `8` | Accepted-payment limit reached (`CAPACITY_EXCEEDED`) |
| `12` | File open, read, write, or close error, or invalid rate table |

## Sample data results

- `PAY-2026-001`: domestic dividend, gross `10000000`, rate `01500`, withholding `1500000`, net `8500000`.
- `PAY-2026-002`: non-resident interest with treaty rate `01500`, gross `5000000`, withholding `750000`, net `4250000`.
- `PAY-2026-003`: non-resident royalty without treaty, rate `03000`, gross `2000000`, withholding `600000`, net `1400000`.
- `PAY-2026-004`: domestic dividend of `30` cents, half-up withholding `5`, net `25`.
- Rejection: `PAY-2026-005|TREATY_RATE_EXCEEDS_STATUTORY`.

Totals: gross `17000030`, withholding `2850005`, net `14150025` cents. Exit code `4`.

## Project layout

- `src/TAXWITH.cbl`: COBOL program.
- `data/withholding_rates.dat`, `data/income_payments.dat`: fictional sample inputs.
- `output/`: result destination.
- `tests/test_taxwith.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/taxwith-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles TAXWITH, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`RATEDD`, `PAYDD`, `POSTDD`, `REJDD`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Only `DIVIDEND`, `INTEREST`, and `ROYALTY` income types, `DOMESTIC` and `NON_RESIDENT` residencies, and one rate per pair are supported.
- There are no country treaties, brackets, allowances, cumulative withholding per payee, tax returns, tax remittance, or tax-system integration.
- Currency, FX, and rounding other than half-up are not handled.
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- There is no persistence, audit trail, or concurrency control; the rate table is reloaded on each run.
- Sample data is fictional and does not represent real payments, payees, or tax liabilities.

## License

MIT. See `../LICENSE`.
