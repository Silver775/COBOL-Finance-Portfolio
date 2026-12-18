# FEEBILL

**[Leer la documentación en español](README.md)**

**Monthly account fee billing**

FEEBILL calculates fictional monthly account fees from a catalog of tariff plans. It combines the base monthly fee, a usage surcharge for excess transactions, a maximum cap, and a minimum-average-balance waiver, then publishes a fee posting file and a rejected-account file.

> Educational portfolio project. It does not charge real fees, modify accounts, or claim validation for production banking or IBM z/OS.

## Features

- Loads and validates the catalog `data/fee_plans.dat` (maximum 20 plans); an invalid line, duplicate plan, or excess plans stops the run with code `12`.
- Requires exactly six pipe-delimited fields per account.
- Validates `ACCOUNT_ID` (1 to 16 characters, no spaces), `CUSTOMER_ID` (1 to 12 characters, no spaces), and `PLAN_ID` (1 to 10 characters, no spaces).
- Validates `AVG_BALANCE_CENTS` as 12 digits, `TXN_COUNT` as 4 digits, and `STATUS` as `ACTIVE` or `INACTIVE` (case-insensitive with outer spaces trimmed).
- Calculates `USAGE_FEE_CENTS` only for transactions above the plan's included allowance.
- Applies the `CAP_CENTS` cap to the total fee and then waives the fee when the average balance reaches `MIN_BALANCE_CENTS`.
- Detects duplicate accounts among accepted rows and rejects inactive accounts or unknown plans.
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

With the supplied sample data (3 plans, 6 valid accounts, and 2 rejected), `./run.sh` exits with code `4`, 2 waived accounts, and total fees billed of 9,325 cents.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production banking environment has been tested.

## Input format

### Fee plans

`data/fee_plans.dat` is headerless pipe-delimited text with exactly six fields per line:

```text
PLAN_ID|MONTHLY_FEE_CENTS|MIN_BALANCE_CENTS|INCLUDED_TXNS|TXN_FEE_CENTS|CAP_CENTS
```

| Field | Length / format | Rule |
|---|---|---|
| `PLAN_ID` | 1 to 10 | Required, no embedded spaces; unique |
| `MONTHLY_FEE_CENTS` | Exactly 12 digits | Base monthly fee in cents |
| `MIN_BALANCE_CENTS` | Exactly 12 digits | Minimum average balance for a waiver, in cents |
| `INCLUDED_TXNS` | Exactly 4 digits | Number of transactions included in the base fee |
| `TXN_FEE_CENTS` | Exactly 8 digits | Price per excess transaction, in cents |
| `CAP_CENTS` | Exactly 12 digits | Maximum total fee cap, in cents |

Blank lines are ignored. Outer spaces are trimmed before validation. Values are unsigned numeric fields interpreted as non-negative integers in cents. If a line does not match the format, a `PLAN_ID` is repeated, or there are more than 20 plans, the run exits with code `12`.

### Accounts

`data/accounts.dat` is headerless pipe-delimited text with exactly six fields per line:

```text
ACCOUNT_ID|CUSTOMER_ID|PLAN_ID|AVG_BALANCE_CENTS|TXN_COUNT|STATUS
```

| Field | Length / format | Rule |
|---|---|---|
| `ACCOUNT_ID` | 1 to 16 | Required, no embedded spaces; unique among accepted accounts |
| `CUSTOMER_ID` | 1 to 12 | Required, no embedded spaces |
| `PLAN_ID` | 1 to 10 | Required, no embedded spaces; must exist in the catalog |
| `AVG_BALANCE_CENTS` | Exactly 12 digits | Average balance in cents |
| `TXN_COUNT` | Exactly 4 digits | Number of transactions in the period |
| `STATUS` | `ACTIVE` or `INACTIVE` | Trimmed and uppercased before comparison |

Input lines are read into 512-character records; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. In the rejected file, `ACCOUNT_ID` is trimmed and truncated to 16 characters when the original value was longer.

## Calculation and output format

```text
excess_txns = max(TXN_COUNT − INCLUDED_TXNS, 0)
USAGE_FEE_CENTS = excess_txns × TXN_FEE_CENTS
subtotal = MONTHLY_FEE_CENTS + USAGE_FEE_CENTS
TOTAL_FEE_CENTS = min(subtotal, CAP_CENTS)
if AVG_BALANCE_CENTS >= MIN_BALANCE_CENTS:
    TOTAL_FEE_CENTS = 0
    WAIVER = MIN_BALANCE
else:
    WAIVER = NONE
```

`BASE_FEE_CENTS` and `USAGE_FEE_CENTS` keep the values calculated before the cap and waiver; `TOTAL_FEE_CENTS` is the final billable amount after applying the cap and, where applicable, the waiver.

`output/fee_postings.dat` contains a header and one row per accepted account:

```text
ACCOUNT_ID|CUSTOMER_ID|PLAN_ID|AVG_BALANCE_CENTS|TXN_COUNT|BASE_FEE_CENTS|USAGE_FEE_CENTS|TOTAL_FEE_CENTS|WAIVER
```

`output/rejected_accounts.dat` contains `ACCOUNT_ID|REASON`.

## Rejection reasons

Validation order determines the first reported reason:

1. `EMPTY_RECORD`: blank line.
2. `EXPECTED_6_FIELDS`: number of separators other than 5 or more than six fields.
3. `ACCOUNT_ID_REQUIRED`, `ACCOUNT_ID_TOO_LONG`, `ACCOUNT_ID_CONTAINS_SPACES`.
4. `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`.
5. `PLAN_ID_REQUIRED`, `PLAN_ID_TOO_LONG`, `PLAN_ID_CONTAINS_SPACES`.
6. `AVG_BALANCE_MUST_BE_12_DIGITS`.
7. `TXN_COUNT_MUST_BE_4_DIGITS`.
8. `INVALID_STATUS`.
9. `PLAN_NOT_FOUND`: plan does not exist in the catalog.
10. `ACCOUNT_INACTIVE`: status is `INACTIVE`.
11. `DUPLICATE_ACCOUNT_ID`: identifier already accepted in an earlier row.
12. `CAPACITY_EXCEEDED`: limit of 500 accepted accounts in the duplicate table.

## Table limits and return codes

- Plan catalog: maximum 20; exceeding it or loading an invalid or duplicate line is a fatal error with code `12`.
- Accepted-account table for duplicate detection: maximum 500. When exceeded, the affected row is rejected with `CAPACITY_EXCEEDED` and the run ends with code `8` (unless a fatal error takes precedence with `12`).
- Duplicate checking is performed before capacity checking.

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejections or table overflow |
| `4` | Batch processed with one or more rejected accounts |
| `8` | An account-table limit was reached (`CAPACITY_EXCEEDED`) |
| `12` | File open, read, write, or close error, or invalid, duplicate, or excess plan in the catalog |

## Sample data results

Loaded plans: `BASIC`, `PREMIUM`, and `SIMPLE`.

| Account | Customer | Plan | Avg balance | Transactions | Base | Usage | Total | Waiver |
|---|---|---|---:|---:|---:|---:|---:|---|
| `ACC-001` | `CUST-ALPHA` | `BASIC` | 250000 | 8 | 1000 | 150 | 0 | `MIN_BALANCE` |
| `ACC-002` | `CUST-BETA` | `PREMIUM` | 100000 | 25 | 2500 | 125 | 2625 | `NONE` |
| `ACC-003` | `CUST-GAMMA` | `SIMPLE` | 60000 | 10 | 500 | 700 | 1200 | `NONE` |
| `ACC-004` | `CUST-DELTA` | `BASIC` | 0 | 100 | 1000 | 4750 | 5000 | `NONE` |
| `ACC-007` | `CUST-ETA` | `PREMIUM` | 600000 | 21 | 2500 | 25 | 0 | `MIN_BALANCE` |
| `ACC-008` | `CUST-THETA` | `SIMPLE` | 10000 | 3 | 500 | 0 | 500 | `NONE` |

- For `ACC-004`, base plus usage (5750) is capped at the `BASIC` cap (5000).
- Rejections: `ACC-005|ACCOUNT_INACTIVE` and `ACC-006|PLAN_NOT_FOUND`.
- Valid accounts: `6`; rejected: `2`; waived: `2`.
- Total base: `8000` cents; total usage: `5750` cents; total billed: `9325` cents.
- Exit code: `4`.

## Project layout

- `src/FEEBILL.cbl`: COBOL program.
- `data/fee_plans.dat`, `data/accounts.dat`: fictional sample inputs.
- `output/`: result destination.
- `tests/test_feebill.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/feebill-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles FEEBILL, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`PLANDD`, `ACCTDD`, `POSTDD`, `REJDD`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Only a single monetary measure in cents is handled; there are no currencies, FX rates, or taxes.
- There is no proration for accounts opened or closed mid-period, overdraft interest, dormancy fees, or actual posting to a ledger.
- The period is a single monthly run, with no history, persistence, audit trail, or concurrency control.
- Tables have fixed limits (20 plans and 500 accepted accounts).
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- Sample data is fictional and does not represent real plans, customers, or accounts.

## License

MIT. See `../LICENSE`.
