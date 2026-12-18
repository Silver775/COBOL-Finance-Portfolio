# ECLPROV

**[Leer la documentación en español](README.md)**

**Expected credit loss provisioning by risk stage**

ECLPROV calculates fictional expected credit loss (ECL) provisions for loans from stage-level PD and LGD parameters. It classifies each loan into stage 1, 2, or 3 based on days past due, calculates exposure not covered by collateral, and publishes a provision file and a rejected-loan file.

> Educational portfolio project. It is not an IFRS 9 model, does not post provisions, and does not claim validation for production banking or IBM z/OS.

## Features

- Loads and validates `data/ecl_parameters.dat` with PD and LGD in basis points for stages 1, 2, and 3; an invalid line or duplicate stage stops the run with code `12`.
- Requires exactly five pipe-delimited fields per loan.
- Validates `LOAN_ID` (1 to 16 characters, no spaces), `CUSTOMER_ID` (1 to 12 characters, no spaces), `DAYS_PAST_DUE` (4 digits), `EAD` (12 digits, greater than zero), and `COLLATERAL` (12 digits, zero allowed).
- Classifies into stage `1` (`DAYS_PAST_DUE = 0`), stage `2` (`1` to `89` days), or stage `3` (`90` days or more).
- Calculates unsecured exposure as `max(EAD − COLLATERAL, 0)`.
- Calculates the provision with the PD and LGD configured for the stage using integer arithmetic in cents.
- Detects duplicate loan identifiers among accepted loans and rejects loans whose stage has no configured parameters.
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

With the supplied sample data (3 parameters, 5 valid loans, and 3 rejected), `./run.sh` exits with code `4` and total provision of 3,780 cents.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production banking environment has been tested.

## Input format

### Stage parameters

`data/ecl_parameters.dat` is headerless pipe-delimited text with exactly three fields per line:

```text
STAGE|PD_BPS|LGD_BPS
```

| Field | Length / format | Rule |
|---|---|---|
| `STAGE` | One digit | Value `1`, `2`, or `3`; unique |
| `PD_BPS` | Exactly 5 digits | Probability of default in basis points; `0` to `10000` |
| `LGD_BPS` | Exactly 5 digits | Loss given default in basis points; `0` to `10000` |

Blank lines are ignored. Outer spaces are trimmed before validation. A malformed line, an out-of-range value, or a duplicate stage stops the run with code `12`.

### Loans

`data/loan_exposures.dat` is headerless pipe-delimited text with exactly five fields per line:

```text
LOAN_ID|CUSTOMER_ID|DAYS_PAST_DUE|EAD|COLLATERAL
```

| Field | Length / format | Rule |
|---|---|---|
| `LOAN_ID` | 1 to 16 | Required, no embedded spaces; unique among accepted loans |
| `CUSTOMER_ID` | 1 to 12 | Required, no embedded spaces |
| `DAYS_PAST_DUE` | Exactly 4 digits | Days past due (non-negative integer `0000` to `9999`) |
| `EAD` | Exactly 12 digits | Exposure in cents; greater than zero |
| `COLLATERAL` | Exactly 12 digits | Collateral in cents; zero allowed; may exceed EAD |

Input lines are read into 512-character records; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. In the rejected file, `LOAN_ID` is trimmed and truncated to 16 characters when the original value was longer.

## Stage classification and provision calculation

The stage is determined from days past due:

| Condition (`DAYS_PAST_DUE`) | Stage |
|---|---|
| `0` | `1` |
| `1` to `89` | `2` |
| `90` or more | `3` |

The stage parameters are then looked up in the loaded catalog. If none exist, the loan is rejected with `STAGE_NOT_CONFIGURED` (this is not a fatal error).

```text
unsecured = max(EAD − COLLATERAL, 0)
pd_amount = (unsecured × PD_BPS + 5000) / 10000
ecl = (pd_amount × LGD_BPS + 5000) / 10000
```

Division is integer division in cents; adding `5000` rounds to the nearest cent when dividing by `10000`. `ECL_CENTS` can be `0` for small exposures.

`output/ecl_provisions.dat` contains a header and one row per accepted loan:

```text
LOAN_ID|CUSTOMER_ID|STAGE|EAD_CENTS|COLLATERAL_CENTS|UNSECURED_CENTS|PD_BPS|LGD_BPS|ECL_CENTS
```

`output/rejected_loans.dat` contains `LOAN_ID|REASON`.

## Rejection reasons

Validation order determines the first reported reason:

1. `EMPTY_RECORD`: blank line.
2. `EXPECTED_5_FIELDS`: number of separators other than 4 or more than five fields.
3. `LOAN_ID_REQUIRED`, `LOAN_ID_TOO_LONG`, `LOAN_ID_CONTAINS_SPACES`.
4. `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`.
5. `DAYS_PAST_DUE_MUST_BE_4_DIGITS`.
6. `EAD_MUST_BE_12_DIGITS`, `EAD_MUST_BE_POSITIVE`.
7. `COLLATERAL_MUST_BE_12_DIGITS`.
8. `DUPLICATE_LOAN_ID`: identifier already accepted in an earlier row.
9. `CAPACITY_EXCEEDED`: limit of 500 accepted loans in the duplicate table.
10. `STAGE_NOT_CONFIGURED`: no loaded parameters exist for the computed stage.

## Table limits and return codes

- Parameter catalog: up to 3 stages (`1`, `2`, and `3`). An invalid line or duplicate stage is a fatal error with code `12`.
- Accepted-loan table for duplicate detection: maximum 500. When exceeded, the affected row is rejected with `CAPACITY_EXCEEDED` and the run ends with code `8` (unless a fatal error takes precedence with `12`).
- Duplicate checking is performed before capacity checking.

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejections or table overflow |
| `4` | Batch processed with one or more rejected loans |
| `8` | The 500 accepted-loan limit was reached (`CAPACITY_EXCEEDED`) |
| `12` | File open, read, write, or close error, or invalid or duplicate parameter in the catalog |

## Sample data results

Loaded parameters: stage `1` (`PD=00050`, `LGD=00450`), stage `2` (`PD=00200`, `LGD=00600`), and stage `3` (`PD=01000`, `LGD=00800`).

| Loan | Customer | Days | Stage | EAD | Collateral | Unsecured | PD | LGD | ECL |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `LOAN-001` | `CUST-ALPHA` | 0 | 1 | 1000000 | 200000 | 800000 | 00050 | 00450 | 180 |
| `LOAN-002` | `CUST-BETA` | 15 | 2 | 2000000 | 500000 | 1500000 | 00200 | 00600 | 1800 |
| `LOAN-003` | `CUST-GAMMA` | 90 | 3 | 3000000 | 3500000 | 0 | 01000 | 00800 | 0 |
| `LOAN-004` | `CUST-DELTA` | 45 | 2 | 1500000 | 0 | 1500000 | 00200 | 00600 | 1800 |
| `LOAN-005` | `CUST-EPS` | 30 | 2 | 1 | 0 | 1 | 00200 | 00600 | 0 |

- Rejections: `LOAN-006|EXPECTED_5_FIELDS`, `LOAN-007|EAD_MUST_BE_POSITIVE`, and `LOAN-008|EXPECTED_5_FIELDS`.
- Valid loans: `5`; rejected: `3`.
- Stage distribution: stage 1 = `1`, stage 2 = `3`, stage 3 = `1`.
- Total EAD: `7500001` cents; total unsecured exposure: `3800001` cents; total provision: `3780` cents.
- Exit code: `4`.

## Project layout

- `src/ECLPROV.cbl`: COBOL program.
- `data/ecl_parameters.dat`, `data/loan_exposures.dat`: fictional sample inputs.
- `output/`: result destination.
- `tests/test_eclprov.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/eclprov-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles ECLPROV, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`PARAMDD`, `LOANDD`, `PROVDD`, `REJDD`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Simplified educational model: stage is based only on days past due; there are no significant-increase-in-credit-risk criteria, forward-looking information, macroeconomic scenarios, or multiple horizons.
- PD and LGD are fixed parameters per stage; there are no cures, recoveries, guarantees beyond collateral, or cash-flow discounting.
- Only a single monetary measure in cents is handled, with no currencies or taxes.
- There is no posting, accrual adjustment, reconciliation, or persistence; tables have fixed limits (3 stages and 500 accepted loans).
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- Sample data is fictional and does not represent real loans, customers, or parameters.

## License

MIT. See `../LICENSE`.
