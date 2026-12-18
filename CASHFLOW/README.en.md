# CASHFLOW

**[Leer la documentación en español](README.md)**

**Liquidity forecast and running balance by account**

CASHFLOW processes a fictional batch of cash movements against opening balances per account, applies each movement in file order, and publishes a projection with the resulting balance and its status (`OK` or `OVERDRAFT`), plus a rejected-item file.

> Educational portfolio project. It does not execute payments, move real money, or claim validation for production banking or IBM z/OS.

## Features

- Reads the process date (`YYYYMMDD`) from `data/process_date.dat`; a missing, empty, or invalid date stops the run with code `12`.
- Loads and validates `data/opening_balances.dat` (maximum 100 accounts); an invalid line, duplicate account, or excess accounts stops the run with code `12`.
- Requires exactly six pipe-delimited fields per cash movement.
- Validates `ITEM_ID` (1 to 16 characters, no spaces), `ACCOUNT_ID` (1 to 16 characters, no spaces), `CURRENCY` (3 letters, normalized to uppercase), `VALUE_DATE` (real `YYYYMMDD` date not earlier than the process date), `DIRECTION` (`IN` or `OUT`), and `AMOUNT_CENTS` (12 digits, greater than zero).
- Checks that the account exists and that the movement currency matches the account currency.
- Detects duplicate item identifiers among accepted movements.
- Accumulates valid movements on each account balance in file order and flags overdrafts when the balance turns negative.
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

With the supplied sample data (3 accounts, 7 valid movements, and 7 rejected), `./run.sh` exits with code `4`, 2 accounts in overdraft, and total outflows of 2,200,050 cents.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production banking environment has been tested.

## Input format

### Process date

`data/process_date.dat` contains a `YYYYMMDD` date on its first line (additional lines are ignored). Trailing spaces are trimmed and the value must be exactly 8 characters long. The minimum accepted year is 1601, and leap years follow the Gregorian rule. If the file is missing, empty, or the date is not real, the run exits with code `12`.

### Opening balances

`data/opening_balances.dat` is headerless pipe-delimited text with exactly three fields per line:

```text
ACCOUNT_ID|CURRENCY|OPENING_BALANCE_CENTS
```

| Field | Length / format | Rule |
|---|---|---|
| `ACCOUNT_ID` | 1 to 16 | Required, no embedded spaces; unique |
| `CURRENCY` | Exactly 3 letters | Trimmed and uppercased |
| `OPENING_BALANCE_CENTS` | Exactly 12 digits | Opening balance in cents; zero allowed |

Blank lines are ignored. A malformed line, duplicate account, or more than 100 accounts stops the run with code `12`.

### Cash movements

`data/cash_items.dat` is headerless pipe-delimited text with exactly six fields per line:

```text
ITEM_ID|ACCOUNT_ID|CURRENCY|VALUE_DATE|DIRECTION|AMOUNT_CENTS
```

| Field | Length / format | Rule |
|---|---|---|
| `ITEM_ID` | 1 to 16 | Required, no embedded spaces; unique among accepted movements |
| `ACCOUNT_ID` | 1 to 16 | Required, no embedded spaces; must exist in `opening_balances.dat` |
| `CURRENCY` | Exactly 3 letters | Trimmed and uppercased; must match the account currency |
| `VALUE_DATE` | Exactly 8 digits `YYYYMMDD` | Real calendar date; minimum year 1601; not before the process date |
| `DIRECTION` | `IN` or `OUT` | Trimmed, no embedded spaces, and uppercased |
| `AMOUNT_CENTS` | Exactly 12 digits | Greater than zero; amount in cents |

Input lines are read into 512-character records; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. In the rejected file, `ITEM_ID` is trimmed and truncated to 16 characters when the original value was longer.

## Processing and output format

Movements are applied in the order they appear in `data/cash_items.dat` (they are not reordered by `VALUE_DATE`):

```text
if DIRECTION = IN:  balance = balance + AMOUNT_CENTS
if DIRECTION = OUT: balance = balance − AMOUNT_CENTS
```

For each valid movement one row is written to `output/cashflow_projection.dat`:

```text
ITEM_ID|ACCOUNT_ID|CURRENCY|VALUE_DATE|DIRECTION|AMOUNT_CENTS|BALANCE_AFTER_CENTS|BALANCE_STATUS
```

- If the resulting balance is negative, `BALANCE_STATUS` is `OVERDRAFT` and `BALANCE_AFTER_CENTS` shows the absolute value of the balance.
- If the resulting balance is zero or positive, `BALANCE_STATUS` is `OK` and `BALANCE_AFTER_CENTS` shows the balance.
- `BALANCE_AFTER_CENTS` is written with 15 digits; `AMOUNT_CENTS` with 12 digits.
- An account is counted as "in overdraft" in the summary if its balance was negative on any valid movement, even if a later movement restores it.

`output/rejected_items.dat` contains `ITEM_ID|REASON`.

## Rejection reasons

Validation order determines the first reported reason:

1. `EMPTY_RECORD`: blank line.
2. `EXPECTED_6_FIELDS`: number of separators other than 5 or more than six fields.
3. `ITEM_ID_REQUIRED`, `ITEM_ID_TOO_LONG`, `ITEM_ID_CONTAINS_SPACES`.
4. `ACCOUNT_ID_REQUIRED`, `ACCOUNT_ID_TOO_LONG`, `ACCOUNT_ID_CONTAINS_SPACES`.
5. `INVALID_CURRENCY`.
6. `INVALID_VALUE_DATE`.
7. `VALUE_DATE_BEFORE_PROCESS`.
8. `INVALID_DIRECTION`.
9. `AMOUNT_MUST_BE_12_DIGITS`, `AMOUNT_MUST_BE_POSITIVE`.
10. `ACCOUNT_NOT_FOUND`.
11. `CURRENCY_MISMATCH`.
12. `DUPLICATE_ITEM_ID`: identifier already accepted in an earlier row.
13. `CAPACITY_EXCEEDED`: limit of 500 accepted movements in the duplicate table.

## Table limits and return codes

- Opening-account table: maximum 100; exceeding it, loading an invalid line, or duplicating an account is a fatal error with code `12`.
- Accepted-movement table for duplicate detection: maximum 500. When exceeded, the affected row is rejected with `CAPACITY_EXCEEDED` and the run ends with code `8` (unless a fatal error takes precedence with `12`).
- Duplicate checking is performed before capacity checking.

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejections or table overflow |
| `4` | Batch processed with one or more rejected movements |
| `8` | The 500 accepted-movement limit was reached (`CAPACITY_EXCEEDED`) |
| `12` | File open, read, write, or close error, missing, empty, or invalid process date, or opening-balance error |

## Sample data results

Process date: `20261231`.

| Account | Currency | Opening balance |
|---|---|---:|
| `ACC-001` | `EUR` | 1000000 |
| `ACC-002` | `USD` | 500000 |
| `ACC-003` | `EUR` | 100000 |

Accepted movements:

| Item | Account | Value date | Direction | Amount | Balance after | Status |
|---|---|---|---:|---:|---:|---|
| `CF-001` | `ACC-001` | 20270105 | `IN` | 250000 | 1250000 | `OK` |
| `CF-002` | `ACC-001` | 20270110 | `OUT` | 500000 | 750000 | `OK` |
| `CF-003` | `ACC-001` | 20270115 | `OUT` | 1000000 | 250000 | `OVERDRAFT` |
| `CF-004` | `ACC-002` | 20270120 | `IN` | 100000 | 600000 | `OK` |
| `CF-005` | `ACC-002` | 20270125 | `OUT` | 700000 | 100000 | `OVERDRAFT` |
| `CF-006` | `ACC-003` | 20270101 | `IN` | 1 | 100001 | `OK` |
| `CF-009` | `ACC-003` | 20261231 | `OUT` | 50 | 99951 | `OK` |

- On `CF-003` the actual balance is −250000 and the row reports `250000` with `OVERDRAFT`; on `CF-005` the actual balance is −100000 and the row reports `100000` with `OVERDRAFT`.
- `CF-009` has a value date equal to the process date and is accepted.
- Rejections: `CF-007|ACCOUNT_NOT_FOUND`, `CF-008|CURRENCY_MISMATCH`, `CF-010|VALUE_DATE_BEFORE_PROCESS`, `CF-011|INVALID_VALUE_DATE`, `CF-012|INVALID_DIRECTION`, `CF-013|AMOUNT_MUST_BE_POSITIVE`, and `CF-001|DUPLICATE_ITEM_ID`.
- Valid movements: `7`; rejected: `7`.
- Total inflows: `350001` cents; total outflows: `2200050` cents; accounts in overdraft: `2`.
- Exit code: `4`.

## Project layout

- `src/CASHFLOW.cbl`: COBOL program.
- `data/process_date.dat`, `data/opening_balances.dat`, `data/cash_items.dat`: fictional sample inputs.
- `output/`: result destination.
- `tests/test_cashflow.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/cashflow-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles CASHFLOW, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`PROCDD`, `OPENDD`, `ITEMDD`, `PROJDD`, `REJDD`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Only a single monetary measure in cents per account is handled; currency is a three-letter control label and no FX conversion is performed.
- There is no ordering by value date, clearing-house processing, minimum balances, credit limits, interest, or bank reconciliation.
- The balance is an in-memory running projection; no accounting entries are generated, and there is no persistence, audit trail, or concurrency control.
- Tables have fixed limits (100 accounts and 500 accepted movements).
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- Sample data is fictional and does not represent real accounts, customers, or movements.

## License

MIT. See `../LICENSE`.
