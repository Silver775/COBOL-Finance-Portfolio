# SEPACHECK

**[Leer la documentación en español](README.md)**

**SEPA payment order pre-validation**

SEPACHECK processes a batch of pipe-delimited payment orders, checks the Spanish IBAN format and its ISO 13616 modulo-97 check digit, validates the amount in cents, currency, reference, and beneficiary, and separates accepted orders from rejected ones.

> Educational portfolio project. It does not validate account ownership, balances, sanctions, mandates, BIC, full EPC rules, or clearing connectivity. It is not a production banking validation engine.

## Features

- Requires exactly six fields per record.
- Validates that `ORDER_ID` is present, up to 20 characters long, and contains no spaces.
- Accepts only 24-character Spanish IBANs (`ES` plus 22 digits) with a valid modulo-97 check digit.
- Requires an integer amount in cents with exactly 12 digits and greater than zero.
- Requires `EUR` currency and non-empty `REFERENCE` and `BENEFICIARY` fields within their maximum lengths.
- Rejects fields that exceed their maximum length instead of truncating and accepting them.
- Checks file status on open, read, write, and close.
- Returns differentiated exit codes: `0`, `4`, and `12`.

## Requirements and execution

Requires GNU/Linux, Bash, and [GnuCOBOL](https://gnucobol.sourceforge.io/) (`cobc`). From this directory:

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

With the supplied sample data (2 valid orders and 4 rejected orders), `./run.sh` exits with code `4`.

## Input format

Input file: `data/payment_orders.dat`. It is headerless, pipe-delimited text with exactly six fields per line:

```text
ORDER_ID|IBAN|AMOUNT_CENTS|CURRENCY|REFERENCE|BENEFICIARY
```

| Field | Length | Rule |
|---|---|---|
| `ORDER_ID` | 1 to 20 | Required, no spaces |
| `IBAN` | 24 | Required, `ES` + 22 digits, modulo 97 = 1 |
| `AMOUNT_CENTS` | 12 | Exactly 12 digits; greater than zero |
| `CURRENCY` | 3 | Exactly `EUR` |
| `REFERENCE` | 1 to 35 | Required |
| `BENEFICIARY` | 1 to 40 | Required |

Example:

```text
ORD0001|ES9121000418450200051332|000000012500|EUR|FACT-2026-001|Proveedor Uno SL
```

Input lines are read into a 256-character record; longer lines may be truncated by the runtime and must not be used as valid input. Leading and trailing spaces in each field are trimmed before validation and before writing the output. The IBAN is normalized to uppercase in the valid-orders file.

## Output and rejection reasons

Two files are produced:

- `output/valid_orders.dat`: header and accepted orders with normalized fields:

  ```text
  ORDER_ID|IBAN|AMOUNT_CENTS|CURRENCY|REFERENCE|BENEFICIARY
  ```

- `output/rejected_orders.dat`: header and rejected orders with a reason:

  ```text
  ORDER_ID|IBAN|REASON
  ```

For rejected orders, `ORDER_ID` and `IBAN` are shown truncated to the column length when the received value was longer, preserving traceability.

| Reason | Meaning |
|---|---|
| `EMPTY_RECORD` | Blank line |
| `EXPECTED_6_FIELDS` | Incorrect number of separators or fields |
| `ORDER_ID_REQUIRED` | `ORDER_ID` is empty |
| `ORDER_ID_TOO_LONG` | `ORDER_ID` exceeds 20 characters |
| `ORDER_ID_CONTAINS_SPACES` | `ORDER_ID` contains spaces |
| `IBAN_REQUIRED` | `IBAN` is empty |
| `IBAN_LENGTH_INVALID` | `IBAN` is not 24 characters long |
| `ONLY_ES_IBAN_SUPPORTED` | IBAN does not start with `ES` |
| `IBAN_CONTAINS_INVALID_CHARACTERS` | IBAN numeric portion contains non-digits |
| `IBAN_CHECKSUM_FAILED` | Modulo-97 remainder is not 1 |
| `AMOUNT_MUST_BE_12_DIGITS` | Amount is non-numeric or not 12 characters long |
| `AMOUNT_MUST_BE_POSITIVE` | Amount equals `000000000000` |
| `UNSUPPORTED_CURRENCY` | Currency is not `EUR` or has an incorrect length |
| `REFERENCE_REQUIRED` | `REFERENCE` is empty |
| `REFERENCE_TOO_LONG` | `REFERENCE` exceeds 35 characters |
| `BENEFICIARY_REQUIRED` | `BENEFICIARY` is empty |
| `BENEFICIARY_TOO_LONG` | `BENEFICIARY` exceeds 40 characters |

### Return codes

| Code | Meaning |
|---:|---|
| `0` | Batch processed without rejected orders |
| `4` | Batch processed with one or more rejected orders |
| `12` | File open, read, write, or close error |

## Project layout

- `src/SEPACHECK.cbl`: COBOL program.
- `data/payment_orders.dat`: fictional sample batch.
- `output/`: result destination.
- `tests/test_sepacheck.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue.
- `docs/funcionamiento.md`: processing rules and flow (Spanish).
- `docs/ibm-zos.md`: IBM z/OS adaptation notes (Spanish).
- `jcl/`: JCL templates that require site-specific adaptation.

## Continuous integration

The workflow `../.github/workflows/sepacheck-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles SEPACHECK, runs its integration tests, and uploads the Linux executable as an artifact when the build succeeds.

## IBM z/OS adaptation

The source uses path-based file assignments (`ASSIGN TO "..."`) specific to GnuCOBOL. IBM Enterprise COBOL requires replacing them with DD names (`INPUTDD`, `VALIDDD`, `REJECTDD`), adapting file organization, record format, and record lengths, and compiling and testing with the installed compiler. The included JCL files are illustrative templates, not a validated z/OS build. See `docs/ibm-zos.md`.

## Known limitations

- Only Spanish IBANs and `EUR` currency are supported.
- The program does not verify that the account exists, that the beneficiary owns it, balances, sanctions, mandates, BIC, EPC business rules, or payment-system connectivity.
- The modulo-97 check digit verifies the formal integrity of the IBAN, not its operational status.
- There is no persistence, audit trail, or concurrency control; the program processes a single sequential file.
- Sample data is fictional and does not represent real accounts or suppliers.

## License

MIT. See `../LICENSE`.
