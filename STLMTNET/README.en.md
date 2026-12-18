# STLMTNET

**[Leer la documentación en español](README.md)**

**Payment-obligation netting by counterparty and currency**

STLMTNET processes a batch of fictional receivable (`RECEIVE`) and payable (`PAY`) obligations, accumulates both sides per counterparty/currency pair, and publishes each pair's net position together with rejected obligations and their reasons.

> Educational portfolio project. It does not execute payments, settle transactions, or claim validation for production banking or IBM z/OS.

## Features

- Requires exactly five pipe-delimited fields per obligation.
- Validates `OBLIGATION_ID` (1 to 16 characters, no spaces), `COUNTERPARTY_ID` (1 to 12 characters, no spaces), a 3-letter currency, direction `RECEIVE` or `PAY`, and a 12-digit positive amount in cents.
- Normalizes currency and direction to uppercase.
- Nets by `(COUNTERPARTY_ID, CURRENCY)` pair without offsetting across counterparties or different currencies.
- Computes the final `RECEIVE`, `PAY`, or `FLAT` direction and net amount.
- Detects duplicate obligation identifiers among accepted obligations.
- Separates valid obligations from rejected ones with stable reason codes.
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

With the supplied sample data (7 valid obligations and 1 rejected), `./run.sh` exits with code `4` and writes 4 positions.

Local verification: compiled without warnings and all integration tests passed with GnuCOBOL 3.2.0 on Windows (MSYS2 Bash). The CI workflow is configured for Ubuntu; neither z/OS nor a production banking environment has been tested.

## Input format

`data/obligations.dat` is headerless pipe-delimited text with exactly five fields per line:

```text
OBLIGATION_ID|COUNTERPARTY_ID|CURRENCY|DIRECTION|AMOUNT_CENTS
```

| Field | Length / format | Rule |
|---|---|---|
| `OBLIGATION_ID` | 1 to 16 | Required, no embedded spaces; unique among accepted obligations |
| `COUNTERPARTY_ID` | 1 to 12 | Required, no embedded spaces |
| `CURRENCY` | 3 letters | Normalized to uppercase |
| `DIRECTION` | `RECEIVE` or `PAY` | Case-insensitive; normalized to uppercase |
| `AMOUNT_CENTS` | Exactly 12 digits | Greater than zero; amount in cents |

Input lines are read into 512-character records; longer lines may be truncated by the GnuCOBOL runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and output. In the rejected file, `OBLIGATION_ID` is trimmed and truncated to 16 characters when the original value was longer, preserving traceability without breaking the column layout.

## Netting and output format

- Each `(COUNTERPARTY_ID, CURRENCY)` pair forms an independent position.
- `RECEIVABLE_CENTS` accumulates amounts of `RECEIVE` obligations; `PAYABLE_CENTS` accumulates amounts of `PAY` obligations.
- The net position is calculated at the end:

```text
if RECEIVABLE_CENTS > PAYABLE_CENTS  -> NET_DIRECTION = RECEIVE, NET_CENTS = RECEIVABLE - PAYABLE
if PAYABLE_CENTS > RECEIVABLE_CENTS  -> NET_DIRECTION = PAY,     NET_CENTS = PAYABLE - RECEIVABLE
if both are equal                    -> NET_DIRECTION = FLAT,    NET_CENTS = 0
```

- Different currencies or different counterparties are never offset.
- Positions are emitted in the order of first appearance in the input file.

`output/net_positions.dat` contains a header and one row per position:

```text
COUNTERPARTY_ID|CURRENCY|RECEIVABLE_CENTS|PAYABLE_CENTS|NET_DIRECTION|NET_CENTS|OBLIGATION_COUNT
```

Amounts (`RECEIVABLE_CENTS`, `PAYABLE_CENTS`, `NET_CENTS`) are written with 15 digits and left zero padding. `OBLIGATION_COUNT` is written without leading zeros. `CURRENCY` and `NET_DIRECTION` are emitted in uppercase. `output/rejected_obligations.dat` contains `OBLIGATION_ID|REASON`.

## Rejection reasons

Validation order determines the first reported reason:

1. `EMPTY_RECORD`: blank line.
2. `EXPECTED_5_FIELDS`: number of separators other than 4 or more than five fields.
3. `OBLIGATION_ID_REQUIRED`, `OBLIGATION_ID_TOO_LONG`, `OBLIGATION_ID_CONTAINS_SPACES`.
4. `COUNTERPARTY_ID_REQUIRED`, `COUNTERPARTY_ID_TOO_LONG`, `COUNTERPARTY_ID_CONTAINS_SPACES`.
5. `INVALID_CURRENCY`: length other than 3 or non-alphabetic characters.
6. `INVALID_DIRECTION`: anything other than `RECEIVE` or `PAY`.
7. `AMOUNT_MUST_BE_12_DIGITS`, `AMOUNT_MUST_BE_POSITIVE`.
8. `DUPLICATE_OBLIGATION_ID`: identifier already accepted in an earlier row.
9. `CAPACITY_EXCEEDED`: limit of 500 accepted obligations or 100 counterparty/currency positions.

## Table limits and return codes

- Accepted-obligation table for duplicate detection: maximum 500.
- Counterparty/currency position table: maximum 100.
- When either limit is exceeded, the affected row is rejected with `CAPACITY_EXCEEDED` and the run ends with code `8` (unless a fatal file error takes precedence with `12`).

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejections or table overflow |
| `4` | Batch processed with one or more rejected obligations |
| `8` | A table limit was reached (`CAPACITY_EXCEEDED`) |
| `12` | File open, read, write, or close error |

## Sample data results

With the eight sample lines (seven valid obligations and one rejected):

- `CP-ALPHA|EUR`: `RECEIVE` 15,000,000, `PAY` 5,000,000, net `RECEIVE` 10,000,000, 2 obligations.
- `CP-ALPHA|USD`: `PAY` 3,000,000, net `PAY` 3,000,000, 1 obligation.
- `CP-BETA|EUR`: `RECEIVE` 2,000,000, `PAY` 2,000,000, net `FLAT` 0, 2 obligations.
- `CP-GAMMA|GBP`: `RECEIVE` 1,250,000, `PAY` 1,000,000, net `RECEIVE` 250,000, 2 obligations.
- Rejection: `OBL-2026-008|AMOUNT_MUST_BE_POSITIVE`.

The run exits with code `4`.

## Project layout

- `src/STLMTNET.cbl`: COBOL program.
- `data/obligations.dat`: fictional sample batch.
- `output/`: result destination.
- `tests/test_stlmtnet.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue (Spanish).
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/stlmtnet-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles STLMTNET, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`OBLDD`, `POSDD`, `REJDD`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Only `RECEIVE` and `PAY` directions and a single currency per obligation are supported.
- There are no value dates, settlement, interest, multilateral netting, cross-currency offsetting, or payment-system integration.
- Positions are not sorted alphabetically; they keep the order of first appearance.
- Inputs are read in 512-character records; longer lines may be truncated by the runtime.
- There is no persistence, audit trail, or concurrency control; the program processes one sequential input file.
- Sample data is fictional and does not represent real counterparties, accounts, or transactions.

## License

MIT. See `../LICENSE`.
