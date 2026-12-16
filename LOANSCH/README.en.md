# LOANSCH

**[Leer la documentación en español](README.md)**

**Loan amortization schedule generator**

LOANSCH generates constant-installment (French amortization) schedules for a batch of loans. It uses exact integer arithmetic in cents to find the minimal monthly payment that repays the principal within the requested term, emits one row per installment plus a per-loan summary, and separates rejected requests with stable reason codes.

> Educational portfolio project. It is not a lending system or financial advice, uses nominal annual rates divided by 12 with integer cent rounding, and has not been validated for production banking or on IBM z/OS.

## Features

- Requires exactly four pipe-delimited fields per loan request.
- Validates `LOAN_ID` (1 to 20 characters, no spaces), a 12-digit positive principal in cents, a 5-digit annual rate in basis points (`00000` to `10000`), and a 3-digit term between `001` and `360` months.
- Calculates monthly interest with exact integer half-up rounding: `(balance × rate_bps + 60000) / 120000`.
- Finds the minimal whole-cent monthly payment by binary search over the integer simulation instead of floating point.
- Rounds the final installment down to the outstanding balance and stops the schedule when the balance reaches zero.
- Emits schedules, summaries, and rejected requests with differentiated exit codes `0`, `4`, and `12`.
- Checks file status on open, read, write, and close.
- Rejects over-length identifiers instead of truncating and accepting them.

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

With the supplied sample data (3 valid loans and 1 rejected request), `./run.sh` exits with code `4`.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production banking environment has been tested.

## Input format

`data/loan_requests.dat` is headerless pipe-delimited text with exactly four fields per line:

```text
LOAN_ID|PRINCIPAL_CENTS|ANNUAL_RATE_BPS|TERM_MONTHS
```

| Field | Length / format | Rule |
|---|---|---|
| `LOAN_ID` | 1 to 20 | Required, no embedded spaces |
| `PRINCIPAL_CENTS` | Exactly 12 digits | Greater than zero; principal in cents |
| `ANNUAL_RATE_BPS` | Exactly 5 digits | Between `00000` and `10000`; nominal annual rate in basis points |
| `TERM_MONTHS` | Exactly 3 digits | Between `001` and `360` months |

Input lines are read into a 512-character record; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. In the rejected file, `LOAN_ID` is trimmed and truncated to 20 characters when the original value was longer.

## Amortization calculation

### Monthly interest

The annual rate in basis points is converted to a nominal monthly rate by dividing by 12 and by 10,000. Monthly interest is computed on the opening balance with exact integer arithmetic and half-up rounding:

```text
interest_cents = (balance_cents × annual_rate_bps + 60000) / 120000
```

Division is integer division (truncation toward zero for non-negative values). The `+ 60000` term is half of the `120000` denominator, implementing half-up rounding because `monthly_rate = rate_bps / 120000`.

### Minimal payment search

No floating point or closed-form annuity formula is used. The monthly payment `K` is defined as the smallest integer number of cents that repays the principal within at most `N = TERM_MONTHS` months. Binary search scans `[0, 2 × principal + 1]`:

- Lower bound `0`: cannot repay a positive principal.
- Upper bound `2 × principal + 1`: with a maximum annual rate of 100% (`10000` bps), first-month interest does not exceed the principal, so this payment repays the loan in month 1.

For each candidate payment, up to `N` months are simulated:

1. Compute monthly interest on the current balance.
2. If the payment is less than or equal to the interest, the balance never decreases and the candidate fails.
3. If the payment is greater than or equal to balance plus interest, the loan is repaid that month and the candidate succeeds.
4. Otherwise reduce the balance by `payment − interest` and continue with the next month.

The simulation is monotonic (if a payment succeeds, any larger payment also succeeds), so binary search finds the exact minimal payment.

### Schedule and final installment

With the regular payment `K`, each month of the generated schedule works as follows:

- If `K` covers balance plus interest, that month's payment is `balance + interest` (the final installment, less than or equal to `K`) and the balance becomes zero.
- Otherwise the payment is `K`, the principal repaid is `K − interest`, and the balance is reduced by that amount.

The schedule stops when the balance reaches zero or after `N` months. Because payments are whole cents, the minimal integer payment can repay the loan before the requested term. For example, with principal `5` cents, rate `0`, and term `4` months, the minimal payment is `2` cents and the loan is repaid in 3 months (`2`, `2`, `1`). In that case `MONTHS_TO_PAYOFF` is `3`, `FINAL_PAYMENT_CENTS` is `1`, and the schedule contains only 3 rows. A classic French amortization would use fractional cents; this prototype always works with whole cents.

### Worked example

For `LOAN-2026-001` (principal `10000000` cents, rate `00650` bps, term `012` months):

- Month 1 interest: `(10000000 × 650 + 60000) / 120000 = 54167` cents.
- Minimal payment: `862965` cents.
- Month 1 principal: `862965 − 54167 = 808798`; balance: `9191202`.
- Final installment (month 12): `862955`; total interest: `355570`; total paid: `10355570`.

## Output files

`output/loan_schedules.dat` contains a header and one row per installment:

```text
LOAN_ID|INSTALLMENT_NO|PAYMENT_CENTS|INTEREST_CENTS|PRINCIPAL_CENTS|BALANCE_CENTS
```

`INSTALLMENT_NO` is 3 digits zero-padded; the four amounts are 14 digits zero-padded. `BALANCE_CENTS` is the balance after the payment.

`output/loan_summary.dat` contains a header and one row per valid loan:

```text
LOAN_ID|PRINCIPAL_CENTS|RATE_BPS|TERM_MONTHS|MONTHLY_PAYMENT_CENTS|FINAL_PAYMENT_CENTS|MONTHS_TO_PAYOFF|TOTAL_INTEREST_CENTS|TOTAL_PAID_CENTS
```

`PRINCIPAL_CENTS` is 12 digits, `RATE_BPS` 5 digits, `TERM_MONTHS` and `MONTHS_TO_PAYOFF` 3 digits, and payments and totals 14 digits zero-padded. `MONTHLY_PAYMENT_CENTS` is the regular payment `K`; `FINAL_PAYMENT_CENTS` is the amount of the last schedule row.

`output/rejected_loans.dat` contains `LOAN_ID|REASON`.

## Rejection reasons

Validation order determines the first reported reason:

1. `EMPTY_RECORD`: blank line.
2. `EXPECTED_4_FIELDS`: number of separators other than 3 or more than four fields.
3. `LOAN_ID_REQUIRED`, `LOAN_ID_TOO_LONG`, `LOAN_ID_CONTAINS_SPACES`.
4. `PRINCIPAL_MUST_BE_12_DIGITS`, `PRINCIPAL_MUST_BE_POSITIVE`.
5. `RATE_MUST_BE_5_DIGITS`, `RATE_OUT_OF_RANGE` (greater than `10000`).
6. `TERM_MUST_BE_3_DIGITS`, `TERM_OUT_OF_RANGE` (outside `001`–`360`).

## Return codes

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejected loans |
| `4` | Batch processed with one or more rejected loans |
| `12` | File open, read, write, or close error |

## Sample data results

The sample file contains three valid loans and one rejected request (`LOAN-BAD-001|TERM_OUT_OF_RANGE`). Outputs include 16 schedule rows (12 + 3 + 1) plus headers, 3 summary rows, and 1 rejection; the exit code is `4`.

## Project layout

- `src/LOANSCH.cbl`: COBOL program.
- `data/loan_requests.dat`: fictional sample batch.
- `output/`: result destination.
- `tests/test_loansch.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/loansch-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles LOANSCH, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`LOANIN`, `SCHEDOUT`, `SUMOUT`, `REJOUT`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Uses nominal annual rate divided by 12 with whole-cent integer rounding; no effective annual rate, fees, insurance, grace periods, or variable rates are modeled.
- No real calendar dates are generated: installments are numbered `001` to `N`.
- Terms are limited to 1–360 months and principals to 12 digits in cents.
- The final payment may be lower than the regular payment, and whole-cent rounding can cause early payoff (shown in the summary).
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- There is no persistence, audit trail, or concurrency control; the program processes one sequential input file.
- Sample data is fictional and does not represent real loans, customers, or contracts.

## License

MIT. See `../LICENSE`.
