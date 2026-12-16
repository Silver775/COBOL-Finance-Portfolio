# LIMITMON

**[Leer la documentación en español](README.md)**

**Credit-limit and FX exposure monitoring**

LIMITMON monitors credit limits per customer and aggregates exposures in multiple currencies, converting them to euro cents with integer FX rates. It loads currencies and customers into internal tables, accumulates valid exposures per customer, calculates utilization in basis points, and flags each customer as `OVER_LIMIT` or `WITHIN_LIMIT`. Invalid records are separated into a rejection file with their source and reason.

> Educational portfolio project. It is not a production risk system, does not query bank systems, and does not model 0- or 3-decimal currencies. It has not been validated on IBM z/OS or in a real banking environment.

## Features

- Loads up to 50 currencies with their FX rate and up to 200 customers with their limit into internal `OCCURS` tables.
- Validates record structure (2, 3, and 4 fields), a 3-letter currency, a positive 7-digit FX rate, a customer ID of 1 to 12 characters without spaces, a `LOW`/`MEDIUM`/`HIGH` risk grade, a positive 12-digit limit, an exposure ID of 1 to 16 characters without spaces, and a positive 11-digit amount.
- Normalizes currencies and risk grades to uppercase; detects duplicate currencies and customers.
- Converts each exposure to euro cents using exact integer arithmetic and half-up rounding: `(amount_minor × rate_micros + 500000) / 1000000`.
- Aggregates exposures per customer, calculates half-up rounded utilization in basis points, and classifies customers as `OVER_LIMIT` (exposure strictly greater than the limit) or `WITHIN_LIMIT`.
- Rejects entries that exceed table capacity with `CAPACITY_EXCEEDED` and returns code `8`; saturates accumulated exposure at `80000000000000` cents as an overflow safeguard.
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

With the supplied sample data (4 currencies and 4 customers loaded, 6 valid exposures, 1 customer over limit, and 5 rejections), `./run.sh` exits with code `4`.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production banking environment has been tested.

## Input formats

All files are headerless pipe-delimited text and are read into 512-character fields; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. The loading order is always currencies, customers, then exposures.

### `data/fx_rates.dat`

```text
CURRENCY|RATE_MICROS
```

| Field | Length / format | Rule |
|---|---|---|
| `CURRENCY` | Exactly 3 letters | Normalized to uppercase; no duplicates |
| `RATE_MICROS` | Exactly 7 digits | Greater than zero; millionths of a euro per major currency unit |

`RATE_MICROS` states how many millionths of a euro one major unit of the currency is worth: `1000000` is parity (EUR), `0920000` is 0.92 EUR per USD, `1170000` is 1.17 EUR per GBP, and `1040000` is 1.04 EUR per CHF. The program assumes all input currencies have two decimal places (cents); under that assumption:

```text
eur_cents = (amount_minor × rate_micros + 500000) / 1000000
```

using integer division and half-up rounding. Currencies with 0 or 3 decimals (JPY, KWD, etc.), spreads, and rate effective dates are not supported. The euro must be present in the table (`EUR|1000000`) to load euro exposures.

### `data/customer_limits.dat`

```text
CUSTOMER_ID|RISK_GRADE|LIMIT_CENTS
```

| Field | Length / format | Rule |
|---|---|---|
| `CUSTOMER_ID` | 1 to 12 | Required, no embedded spaces; no duplicates; case-sensitive |
| `RISK_GRADE` | `LOW`, `MEDIUM`, or `HIGH` | Normalized to uppercase; informational |
| `LIMIT_CENTS` | Exactly 12 digits | Greater than zero; limit in euro cents |

### `data/exposures.dat`

```text
EXPOSURE_ID|CUSTOMER_ID|CURRENCY|AMOUNT_MINOR
```

| Field | Length / format | Rule |
|---|---|---|
| `EXPOSURE_ID` | 1 to 16 | Required, no embedded spaces |
| `CUSTOMER_ID` | 1 to 12 | Required, no embedded spaces; must exist in the customer table |
| `CURRENCY` | Exactly 3 letters | Normalized to uppercase; must exist in the currency table |
| `AMOUNT_MINOR` | Exactly 11 digits | Greater than zero; amount in minor units (cents) of the currency |

The customer check runs before the currency check; if the customer or currency was rejected during loading, the exposure is rejected with `UNKNOWN_CUSTOMER` or `UNKNOWN_CURRENCY`. Only the euro total per customer is accumulated.

## Utilization, status, and output

For each loaded customer, in loading order:

```text
utilization_bps = (exposure_eur_cents × 10000 + limit_eur_cents / 2) / limit_eur_cents
```

Division is integer and the result is basis points rounded half-up (`10000` bps = 100% of the limit). Status is `OVER_LIMIT` when exposure is strictly greater than the limit and `WITHIN_LIMIT` otherwise (including utilization exactly equal to 10000 bps). The risk grade does not change the calculation.

`output/limit_utilization.dat` contains a header and one row per customer:

```text
CUSTOMER_ID|RISK_GRADE|LIMIT_EUR_CENTS|EXPOSURE_EUR_CENTS|UTILIZATION_BPS|STATUS
```

`LIMIT_EUR_CENTS` is 12 digits zero-padded, `EXPOSURE_EUR_CENTS` is 15 digits zero-padded, and `UTILIZATION_BPS` is written without leading zeros. `RISK_GRADE` is emitted in uppercase.

`output/rejected_records.dat` contains a header and one row per rejection, in processing order (currencies, customers, exposures):

```text
SOURCE|KEY|REASON
```

`SOURCE` is `RATE`, `LIMIT`, or `EXPOSURE`. `KEY` is the first field of the record (currency, customer ID, or exposure ID) trimmed and limited to 16 characters in the rejection output. For exposure rejections caused by the customer, `KEY` is still the exposure ID.

### Sample data results

```text
CUSTOMER_ID|RISK_GRADE|LIMIT_EUR_CENTS|EXPOSURE_EUR_CENTS|UTILIZATION_BPS|STATUS
CUST-001|LOW|000001000000|000000001152000|11520|OVER_LIMIT
CUST-002|MEDIUM|000005000000|000000003270000|6540|WITHIN_LIMIT
CUST-003|HIGH|000002000000|000000001040000|5200|WITHIN_LIMIT
CUST-004|LOW|000000500000|000000000000000|0|WITHIN_LIMIT
```

Rejections: `RATE|JPY|RATE_MUST_BE_POSITIVE`, `LIMIT|BAD-CUST|LIMIT_MUST_BE_POSITIVE`, `EXPOSURE|EXP-2026-007|UNKNOWN_CURRENCY`, `EXPOSURE|EXP-2026-008|UNKNOWN_CUSTOMER`, and `EXPOSURE|EXP-2026-009|AMOUNT_MUST_BE_11_DIGITS`. Exit code: `4`.

## Rejection reasons

First applicable reason in validation order:

- `RATE`: `EMPTY_RECORD`, `EXPECTED_2_FIELDS`, `INVALID_CURRENCY`, `RATE_MUST_BE_7_DIGITS`, `RATE_MUST_BE_POSITIVE`, `DUPLICATE_CURRENCY`, `CAPACITY_EXCEEDED`.
- `LIMIT`: `EMPTY_RECORD`, `EXPECTED_3_FIELDS`, `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`, `INVALID_RISK_GRADE`, `LIMIT_MUST_BE_12_DIGITS`, `LIMIT_MUST_BE_POSITIVE`, `DUPLICATE_CUSTOMER_ID`, `CAPACITY_EXCEEDED`.
- `EXPOSURE`: `EMPTY_RECORD`, `EXPECTED_4_FIELDS`, `EXPOSURE_ID_REQUIRED`, `EXPOSURE_ID_TOO_LONG`, `EXPOSURE_ID_CONTAINS_SPACES`, `CUSTOMER_ID_REQUIRED`, `CUSTOMER_ID_TOO_LONG`, `CUSTOMER_ID_CONTAINS_SPACES`, `INVALID_CURRENCY`, `AMOUNT_MUST_BE_11_DIGITS`, `AMOUNT_MUST_BE_POSITIVE`, `UNKNOWN_CUSTOMER`, `UNKNOWN_CURRENCY`.

## Return codes

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejections, limit breaches, or overflows |
| `4` | Batch processed with one or more rejected records or at least one `OVER_LIMIT` customer |
| `8` | Table capacity overflow (more than 50 currencies or 200 customers) or accumulated exposure saturation |
| `12` | File open, read, write, or close error |

Precedence: `12` over `8`, `8` over `4`, `4` over `0`. Exposure saturation occurs if a customer exceeds `80000000000000` cents: exposure is capped at that value and code `8` is set without an extra rejection record.

## Project layout

- `src/LIMITMON.cbl`: COBOL program.
- `data/fx_rates.dat`, `data/customer_limits.dat`, `data/exposures.dat`: fictional sample inputs.
- `output/`: result destination.
- `tests/test_limitmon.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/limitmon-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles LIMITMON, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`FXIN`, `LIMITIN`, `EXPOIN`, `UTILOUT`, `REJOUT`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Only two-decimal currencies are supported; conversion does not model JPY (0 decimals), KWD (3 decimals), spreads, effective dates, or multiple rates.
- FX rates and limits are loaded into fixed-capacity in-memory tables (50 currencies and 200 customers); exceeding them rejects entries with `CAPACITY_EXCEEDED` and returns code `8`.
- There are no limits by product, sector, or group, and no position netting; the risk grade is informational.
- Each exposure is rounded to euro cents before aggregation; individual exposures are not retained.
- In `rejected_records.dat`, keys are truncated to 16 characters when the original value is longer.
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- There is no persistence, audit trail, or concurrency control; the program processes three sequential input files.
- Sample data is fictional and does not represent real customers, limits, currencies, or exposures.

## License

MIT. See `../LICENSE`.
