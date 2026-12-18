# ARAGING

**[Leer la documentación en español](README.md)**

**Accounts receivable aging by customer and due-date bucket**

ARAGING classifies fictional open invoices into aging buckets relative to a process date and aggregates amounts by customer. It computes days past due from real calendar dates, separates valid from rejected invoices with stable reason codes, and publishes a per-customer aging report and a rejection file.

> Educational portfolio project. It does not post collections, modify invoices, or claim validation for production banking or IBM z/OS.

## Features

- Reads the process date (`YYYYMMDD`) from `data/process_date.dat`; a missing, empty, or invalid date stops the run with code `12`.
- Requires exactly four pipe-delimited fields per invoice.
- Validates `INVOICE_ID` (1 to 16 characters, no spaces), `CUSTOMER_ID` (1 to 12 characters, no spaces), a real due date (`YYYYMMDD`, minimum year 1601), and a 12-digit positive outstanding amount in cents.
- Computes days past due as the actual calendar-day difference between the process date and the due date.
- Classifies each invoice as `CURRENT` (due today or in the future), `1-30`, `31-60`, `61-90`, or `OVER_90` (91 days or more).
- Aggregates the five buckets, total, and invoice count per customer in order of first appearance.
- Detects duplicate invoice identifiers among accepted invoices.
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

With the supplied sample data (6 valid invoices and 1 rejected), `./run.sh` exits with code `4`, 3 customers with balances, and total outstanding of 2,800,001 cents.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production banking environment has been tested.

## Input format

### Process date

`data/process_date.dat` contains a `YYYYMMDD` date on its first line (additional lines are ignored). Trailing spaces are trimmed and the value must be exactly 8 characters long. The minimum accepted year is 1601, and leap years follow the Gregorian rule.

### Invoices

`data/open_invoices.dat` is headerless pipe-delimited text with exactly four fields per line:

```text
INVOICE_ID|CUSTOMER_ID|DUE_DATE|OUTSTANDING_CENTS
```

| Field | Length / format | Rule |
|---|---|---|
| `INVOICE_ID` | 1 to 16 | Required, no embedded spaces; unique among accepted invoices |
| `CUSTOMER_ID` | 1 to 12 | Required, no embedded spaces |
| `DUE_DATE` | Exactly 8 digits `YYYYMMDD` | Real calendar date; minimum year 1601; Gregorian leap years |
| `OUTSTANDING_CENTS` | Exactly 12 digits | Greater than zero; outstanding balance in cents |

Input lines are read into 512-character records; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. In the rejected file, `INVOICE_ID` is trimmed and truncated to 16 characters when the original value was longer, preserving traceability without breaking the column layout.

## Classification and output format

```text
days_past_due = INTEGER-OF-DATE(process_date) − INTEGER-OF-DATE(due_date)
```

| Condition (`days_past_due`) | Bucket | Output column |
|---|---|---|
| `<= 0` | Not yet due or due today | `CURRENT_CENTS` |
| `1` to `30` | 1 to 30 days past due | `DAYS_1_30_CENTS` |
| `31` to `60` | 31 to 60 days past due | `DAYS_31_60_CENTS` |
| `61` to `90` | 61 to 90 days past due | `DAYS_61_90_CENTS` |
| `91` or more | More than 90 days past due | `DAYS_OVER_90_CENTS` |

Each valid invoice adds its full amount to the matching bucket and to the customer total. Customers are emitted in order of first appearance in the input file.

`output/aging_by_customer.dat` contains a header and one row per customer:

```text
CUSTOMER_ID|CURRENT_CENTS|DAYS_1_30_CENTS|DAYS_31_60_CENTS|DAYS_61_90_CENTS|DAYS_OVER_90_CENTS|TOTAL_CENTS|INVOICE_COUNT
```

All six amounts are written with 15 digits and left zero padding. `INVOICE_COUNT` is written without leading zeros. `output/rejected_invoices.dat` contains `INVOICE_ID|REASON`.

## Rejection reasons

Validation order determines the first reported reason:

1. `EMPTY_RECORD`: blank line.
2. `EXPECTED_4_FIELDS`: number of separators other than 3 or more than four fields.
3. `INVOICE_ID_REQUIRED`, `INVOICE_ID_TOO_LONG`, `INVOICE_ID_CONTAINS_SPACES`.
4. `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`.
5. `INVALID_DUE_DATE`.
6. `OUTSTANDING_MUST_BE_12_DIGITS`, `OUTSTANDING_MUST_BE_POSITIVE`.
7. `DUPLICATE_INVOICE_ID`: identifier already accepted in an earlier row.
8. `CAPACITY_EXCEEDED`: limit of 500 accepted invoices or 100 distinct customers.

## Table limits and return codes

- Accepted-invoice table for duplicate detection: maximum 500.
- Customer table for aging aggregation: maximum 100.
- When the invoice table is full, or the customer table is full and an invoice for a new customer arrives, the affected row is rejected with `CAPACITY_EXCEEDED` and the run ends with code `8` (unless a fatal file or date error takes precedence with `12`). Later invoices for existing customers can still be accepted while the invoice table has capacity.

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejections or table overflow |
| `4` | Batch processed with one or more rejected invoices |
| `8` | A table limit was reached (`CAPACITY_EXCEEDED`) |
| `12` | File open, read, write, or close error, or missing, empty, or invalid process date |

## Sample data results

Process date: `20261231`.

| Customer | `CURRENT` | `1-30` | `31-60` | `61-90` | `>90` | `TOTAL` | Invoices |
|---|---:|---:|---:|---:|---:|---:|---:|
| `CUST-ALPHA` | 1200001 | 500000 | 0 | 0 | 0 | 1700001 | 3 |
| `CUST-BETA` | 0 | 0 | 750000 | 0 | 250000 | 1000000 | 2 |
| `CUST-GAMMA` | 0 | 0 | 0 | 0 | 100000 | 100000 | 1 |

- Valid: `6`; rejected: `1` (`INV-2026-007|INVALID_DUE_DATE`).
- Total outstanding: `2800001` cents.
- Exit code: `4`.

## Project layout

- `src/ARAGING.cbl`: COBOL program.
- `data/process_date.dat`, `data/open_invoices.dat`: fictional sample inputs.
- `output/`: result destination.
- `tests/test_araging.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/araging-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles ARAGING, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`PROCDD`, `INVDD`, `AGINGDD`, `REJDD`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Only invoices with a due date and positive balance in a single monetary measure are handled; there are no currencies or FX rates.
- There are no issue dates, partial collections, late-payment interest, write-offs, bad-debt provisions, or accounting integration.
- Classification uses calendar days relative to the due date and applies no holiday calendars.
- Tables have fixed limits (100 customers and 500 accepted invoices), and there is no persistence, audit trail, or concurrency control.
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- Sample data is fictional and does not represent real customers, invoices, or balances.

## License

MIT. See `../LICENSE`.
