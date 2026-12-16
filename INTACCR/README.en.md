# INTACCR

**[Leer la documentación en español](README.md)**

**Daily interest accrual for deposit and loan accounts**

INTACCR computes accrued interest for a batch of accounts between each account's last accrual date and a common process date. It uses exact integer arithmetic in cents and basis points, half-up rounding, and the day-count conventions `ACT/360`, `ACT/365`, and `30E/360`. It separates valid accounts from rejected ones with stable reason codes.

> Educational portfolio project. It is not an accounting ledger, does not update balances, and has not been validated for production banking or on IBM z/OS.

## Features

- Reads the process date (`YYYYMMDD`) from `data/process_date.dat`; a missing, empty, or invalid date stops the run with code `12`.
- Requires exactly six pipe-delimited fields per account record.
- Validates `ACCOUNT_ID` (1 to 16 characters, no spaces), `PRODUCT` (`DEPOSIT` or `LOAN`, case-insensitive), a 12-digit positive principal in cents, a 5-digit annual rate in basis points (`00000` to `10000`), a supported day-count convention, and a real last accrual date not later than the process date.
- Computes the accrual period in days with `ACT/360`, `ACT/365`, or `30E/360`; rejects periods longer than 366 days.
- Rounds interest half-up using exact integer arithmetic: no floating point.
- Emits `PAYABLE` for deposits and `RECEIVABLE` for loans.
- Rejects fields that exceed their maximum length instead of truncating and accepting them.
- Checks file status on open, read, write, and close.
- Returns differentiated exit codes: `0`, `4`, and `12`.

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

With the supplied sample data (4 valid accounts and 1 rejected account), `./run.sh` exits with code `4` and an accrued interest total of 22,596 cents.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production banking environment has been tested.

## Input format

### Process date

`data/process_date.dat` contains a `YYYYMMDD` date on its first line (additional lines are ignored). Trailing spaces are trimmed and the value must be exactly 8 characters long. The minimum accepted year is 1601, and leap years follow the Gregorian rule.

### Accounts

`data/accrual_accounts.dat` is headerless pipe-delimited text with exactly six fields per line:

```text
ACCOUNT_ID|PRODUCT|PRINCIPAL_CENTS|RATE_BPS|DAY_COUNT|LAST_ACCRUAL_DATE
```

| Field | Length / format | Rule |
|---|---|---|
| `ACCOUNT_ID` | 1 to 16 | Required, no embedded spaces |
| `PRODUCT` | `DEPOSIT` or `LOAN` | Normalized to uppercase |
| `PRINCIPAL_CENTS` | Exactly 12 digits | Greater than zero; amount in cents |
| `RATE_BPS` | Exactly 5 digits | Between `00000` and `10000`; annual rate in basis points |
| `DAY_COUNT` | `ACT/360`, `ACT/365`, or `30E/360` | Normalized to uppercase |
| `LAST_ACCRUAL_DATE` | Exactly 8 digits `YYYYMMDD` | Real calendar date, not after the process date |

Input lines are read into a 512-character record; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. In the rejected file, `ACCOUNT_ID` is trimmed and truncated to 16 characters when the original value was longer, preserving traceability without breaking the column layout.

## Interest calculation

- `PRINCIPAL_CENTS` is expressed in euro cents.
- `RATE_BPS` is a nominal annual rate in basis points: `00350` means 350 bps = 3.50% per year.
- Interest uses exact integer arithmetic with half-up rounding:

```text
interest_cents = (principal_cents × rate_bps × days + denominator / 2) / denominator
```

where the division is integer division and `denominator = 10000 × base`, with `base = 365` for `ACT/365` and `base = 360` for `ACT/360` and `30E/360`. Since all inputs are non-negative, adding `denominator / 2` before dividing implements half-up rounding without floating point.

### Day-count conventions

| Convention | `days` calculation | Denominator basis |
|---|---|---:|
| `ACT/360` | Actual calendar days between the last accrual date and the process date | 360 |
| `ACT/365` | Actual calendar days between both dates (leap years do not change the basis) | 365 |
| `30E/360` | `360 × (Y2 − Y1) + 30 × (M2 − M1) + (D2′ − D1′)`, replacing day `31` with `30` in both dates | 360 |

`30E/360` is the European 30/360 convention: it only adjusts day 31 to 30 and does not apply end-of-February adjustments from other variants (such as 30E/360 ISDA). For example, from `20261130` to `20261231` the result is 30 days because 31 December is treated as day 30. For `ACT/360` and `ACT/365` the difference between real calendar dates is used (`FUNCTION INTEGER-OF-DATE`).

A last accrual date later than the process date is rejected with `DATE_BEFORE_LAST_ACCRUAL`. If the resulting number of days exceeds 366, the account is rejected with `ACCRUAL_PERIOD_TOO_LONG`; periods longer than one year are not accepted. For `30E/360` the adjusted difference is also checked for negative values.

### Accounting direction and output format

- `DEPOSIT` produces `DIRECTION = PAYABLE` (interest owed to the depositor).
- `LOAN` produces `DIRECTION = RECEIVABLE` (interest earned by the lender).

`output/accrual_postings.dat` contains a header and one row per valid account:

```text
ACCOUNT_ID|PRODUCT|PRINCIPAL_CENTS|RATE_BPS|DAY_COUNT|DAYS|INTEREST_CENTS|DIRECTION
```

`PRINCIPAL_CENTS` (12 digits), `RATE_BPS` (5 digits), and `INTEREST_CENTS` (14 digits) are zero-padded on the left. `DAYS` is written without leading zeros (`0`, `1`, `30`, etc.). `PRODUCT` and `DAY_COUNT` are emitted in uppercase. `output/rejected_accounts.dat` contains `ACCOUNT_ID|REASON`.

## Rejection reasons

Validation order determines the first reported reason:

1. `EMPTY_RECORD`: blank line.
2. `EXPECTED_6_FIELDS`: number of separators other than 5 or more than six fields.
3. `ACCOUNT_ID_REQUIRED`, `ACCOUNT_ID_TOO_LONG`, `ACCOUNT_ID_CONTAINS_SPACES`.
4. `INVALID_PRODUCT`: product other than `DEPOSIT` or `LOAN`.
5. `PRINCIPAL_MUST_BE_12_DIGITS`, `PRINCIPAL_MUST_BE_POSITIVE`.
6. `RATE_MUST_BE_5_DIGITS`, `RATE_OUT_OF_RANGE` (greater than `10000`).
7. `INVALID_DAY_COUNT`.
8. `INVALID_LAST_ACCRUAL_DATE`.
9. `DATE_BEFORE_LAST_ACCRUAL`.
10. `ACCRUAL_PERIOD_TOO_LONG` (more than 366 days).

## Return codes

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejected accounts |
| `4` | Batch processed with one or more rejected accounts |
| `12` | File open, read, write, or close error, or missing/invalid process date |

## Sample data results

With `data/process_date.dat = 20261231` and the five sample lines, the program writes 4 postings (`DEP-2026-001` with 96 cents, `LOAN-2026-001` with 1,667 cents, `DEP-2026-002` with 20,833 cents over 30 days, and `DEP-2026-003` with 0 cents), rejects `BAD-2026-001|INVALID_DAY_COUNT`, reports 22,596 cents of total accrual, and exits with code `4`.

## Project layout

- `src/INTACCR.cbl`: COBOL program.
- `data/process_date.dat`, `data/accrual_accounts.dat`: fictional sample inputs.
- `output/`: result destination.
- `tests/test_intaccr.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/intaccr-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles INTACCR, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`PROCDD`, `ACCDD`, `POSTDD`, `REJDD`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Only `DEPOSIT` and `LOAN` products and the three listed day-count conventions are supported.
- No holiday calendars, compounding, taxes, withholding, fees, balance updates, or accrual-date updates are implemented.
- Interest is rounded once per account and period; it is not accrued day by day.
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- There is no persistence, audit trail, or concurrency control; the program processes one sequential input file and one process date.
- Sample data is fictional and does not represent real accounts, customers, or transactions.

## License

MIT. See `../LICENSE`.
