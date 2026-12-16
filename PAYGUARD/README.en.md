# PAYGUARD

**[Leer la documentación en español](README.md)**

**Batch idempotency screening for payment attempts**

PAYGUARD processes a payment-attempt batch and classifies each record using its idempotency key. It demonstrates how to identify retries, avoid counting the same operation twice within one batch, and detect conflicting reuse of a key.

> Educational portfolio project. It is not a payment authorization engine, fraud-detection system, or production-ready idempotency service.

## Features

- Accepts the first valid occurrence of each idempotency key.
- Marks a repeated key with the same merchant and amount as `DUPLICATE`.
- Marks reuse of a key with a different merchant or amount as `KEY_CONFLICT`.
- Rejects malformed records, blank required fields, amounts that are not exactly twelve digits, zero amounts, and unsupported statuses.
- Stores up to 3,000 unique keys in memory per run.
- Checks file status and returns differentiated process exit codes.

Duplicate comparison does not depend on the transaction ID or the `POSTED`/`RETRY` status. A retry may carry a new technical ID and a different status, but it must preserve the same key, merchant, and amount.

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

## Input format

Input file: `data/payments.dat`. It is headerless, pipe-delimited text with exactly five fields per line:

| Field | Maximum length | Rule |
|---|---:|---|
| `TX_ID` | 24 | Required |
| `IDEMPOTENCY_KEY` | 40 | Required |
| `MERCHANT` | 30 | Required |
| `AMOUNT_CENTS` | 12 | Exactly 12 digits; greater than zero |
| `STATUS` | 12 | `POSTED` or `RETRY` |

The amount is expressed in minor currency units, without a decimal separator or sign. For example, `000000002499` represents 24.99 in a currency with two decimal places. No currency is assumed by the sample.

Example:

```text
TX0001|IDEMP-1001|SHOP-01|000000002499|POSTED
TX0002|IDEMP-1001|SHOP-01|000000002499|RETRY
TX0003|IDEMP-1001|SHOP-02|000000002499|POSTED
```

## Output and return codes

The program writes `output/payment_screening.dat`, including a header with `TX_ID|IDEMPOTENCY_KEY|RESULT|DETAIL`.

| Result | Meaning |
|---|---|
| `ACCEPTED` | First valid occurrence of the key |
| `DUPLICATE` | Same key, merchant, and amount already processed |
| `KEY_CONFLICT` | Existing key reused with a different merchant or amount |
| `INVALID` | Invalid record or field |
| `TABLE_FULL` | Maximum of 3,000 unique keys reached |

| Return code | Meaning |
|---:|---|
| `0` | Batch completed without invalid records, conflicts, or table overflow |
| `4` | Batch was read, but contains invalid records, conflicts, or keys that could not be stored due to capacity |
| `12` | File open, read, write, or close error |

Duplicates are expected business outcomes and do not raise the return code on their own.

## Project layout

- `src/PAYGUARD.cbl`: COBOL program.
- `data/payments.dat`: fictional sample batch.
- `output/`: result destination.
- `tests/test_payguard.sh`: automated integration tests.
- `tests/casos_prueba.md`: test-scenario catalogue.
- `docs/funcionamiento.md`: processing rules and flow.
- `docs/ibm-zos.md`: IBM z/OS adaptation notes.
- `jcl/`: JCL templates that require site-specific adaptation.

## Known limitations

The idempotency table is held in memory and is lost when the process ends. It does not protect against concurrent executions or rerunning the same batch in separate processes. A real implementation requires shared transactional persistence, uniqueness constraints, concurrency handling, and a retention policy. The program does not connect to an authorization system or execute debits or credits.

## License

MIT. See `../LICENSE`.
