# BANKRECON — Transaction-level bank reconciliation

**[Leer la documentación en español](README.md)**

BANKRECON is a COBOL portfolio application that compares bank statement entries with an internal ledger. It groups components sharing the same transaction ID, calculates their net amount, and highlights mismatches, missing operations, reversals, and exact duplicate lines.

> **Scope:** educational portfolio project using fictional data only. It is not a certified banking product, does not implement clearing-house rules, and must not be connected to production systems.

## The problem

A single business transaction may be represented by several statement or ledger lines: an original debit and a reversal, settlement components, or adjustments. Comparing each line independently can create false exceptions. BANKRECON groups entries by transaction ID and compares the net amount across both sources.

## Features

- Batch processing of two sequential input files.
- Grouping of multiple lines by transaction ID.
- Signed integer arithmetic; negative amounts represent reversals or cancellations.
- Exact duplicate-line detection without treating distinct components as duplicates.
- Validation of record structure, ID, reference, calendar date, and amount.
- Classification of matched, mismatched, partial-review, and one-sided transactions.
- Detailed report with net amounts, component counts, reversals, and differences.
- File-status checks and controlled failure on read, write, or capacity errors.

## Requirements

- GNU/Linux (or a UNIX-like environment with Bash and GnuCOBOL).
- GnuCOBOL 3.x with `cobc` available on `PATH`.
- No database or third-party runtime dependencies.

On Debian/Ubuntu:

```bash
sudo apt-get update
sudo apt-get install -y gnucobol
```

## Build and run

From the `BANKRECON` directory:

```bash
./build.sh
./run.sh
```

Or use Make:

```bash
make
make run
make test
```

The executable is created at `bin/BANKRECON`. Input and output paths are relative to the `BANKRECON` directory; the supplied scripts change to that directory before execution.

## Input format

Both files are headerless text files with four pipe-delimited fields:

```text
OPERATION_ID|YYYYMMDD|SIGNED_MINOR_UNITS|REFERENCE
```

Example:

```text
PAY-1001|20261201|+000000012500|CARD-SETTLEMENT
PAY-1001|20261202|-000000002000|REVERSAL-001
```

| Field | Rule |
|---|---|
| `OPERATION_ID` | Required, up to 20 characters, no spaces. Used as the grouping key. |
| `YYYYMMDD` | Required calendar date, including leap-year validation. |
| `SIGNED_MINOR_UNITS` | `+` or `-` followed by exactly 12 digits. Example: `+000000012500` represents 12,500 minor units. |
| `REFERENCE` | Required, up to 30 characters. |

- `data/bank_movements.dat`: bank statement entries.
- `data/core_movements.dat`: internal ledger entries.
- Fields longer than the stated maximum are rejected as `INVALID_ROW`; they are never silently truncated and accepted.
- Lines are read into a 256-character record; a longer line may be truncated by the runtime and is outside the supported input format.
- Amounts are expressed in minor currency units (for example, cents), without a decimal separator or currency symbol.
- A batch must contain a single currency. Currency identification and cross-currency conversion are outside this version's scope.

## Reconciliation rules

1. Each source is grouped by `OPERATION_ID`.
2. Lines identical across all fields are exact duplicates; they are excluded from totals and counted.
3. Distinct lines with the same ID are treated as components of one operation; signed amounts are added together.
4. If an ID exists in both sources and the net amounts match, the result is `MATCH`.
5. If net amounts differ and at least one source contains multiple lines, the result is `PARTIAL_RECON`. This is an exception requiring review of the residual balance; it does not mean the difference has been resolved.
6. If net amounts differ and both sources contain one line, the result is `AMOUNT_MISMATCH`.
7. IDs found only in the bank statement are `BANK_ONLY`; IDs found only in the internal ledger are `CORE_ONLY`.
8. Invalid lines are reported as `INVALID_ROW` and excluded from totals.

### Report statuses

| Status | Meaning |
|---|---|
| `MATCH` | Bank and internal net amounts match. |
| `PARTIAL_RECON` | Multiple components exist and net amounts differ; residual balance needs investigation. |
| `AMOUNT_MISMATCH` | The ID exists in both sources, but net amounts differ. |
| `BANK_ONLY` | The operation appears only in the bank statement. |
| `CORE_ONLY` | The operation appears only in the internal ledger. |
| `INVALID_ROW` | Input record has invalid structure or data; source and received content are included. |

Exact duplicate lines are excluded from net amounts and counted in the console summary. Lines sharing an ID but differing in date, amount, or reference are not treated as duplicates; they may be valid components or reversals.

## Output

The program writes `output/reconciliation_report.dat`. It contains a header, one row per grouped operation, and input exceptions. Columns:

```text
OPERATION_ID|STATUS|BANK_NET_MINOR|CORE_NET_MINOR|BANK_ROWS|CORE_ROWS|BANK_REVERSALS|CORE_REVERSALS|DIFFERENCE_MINOR|DETAIL
```

`DIFFERENCE_MINOR` is **bank net amount minus internal net amount**. For a `CORE_ONLY` operation, the bank net and bank row count are zero, and the difference is the negative of the internal net amount. Numeric report fields are human-readable edited values; leading padding spaces may appear before digits.

A console summary displays status counts, exact duplicates, invalid rows, and reversals.

## Automated tests

```bash
make test
# or
./tests/test_bankrecon.sh
```

Integration tests cover:

- Exact match and amount mismatch.
- Operations present in only one source.
- A debit and reversal offsetting through net aggregation.
- A multi-component operation with a residual balance (`PARTIAL_RECON`).
- Exact duplicate lines.
- An impossible date, incomplete records, invalid amounts, and overlong identifiers or references in both sources.
- Capacity overflow, return code 8, and an empty report.

The test script backs up and restores sample input files, including when a test fails. The reconciliation output is regenerated on each run.

## Capacity and failure behavior

- Maximum 2,000 distinct valid input lines per source and 2,000 grouped IDs per source. Exact duplicate lines are discarded before allocating an entry.
- Maximum 2,000 invalid records retained for the report.
- If a capacity is exceeded, the batch exits with a non-zero return code instead of producing a report that looks complete.
- Exact duplicate lines do not allocate another grouped operation, but are checked against the seen-line table.
- Table lookup is linear. This is a small-batch educational implementation, not a high-volume processing engine.
- Amounts use integer minor units; no floating-point rounding is involved. Arithmetic overflow is checked and cancels the batch if a net amount exceeds the working field.

## GitHub Actions

The workflow `../.github/workflows/cobol-build.yml` installs GnuCOBOL on an Ubuntu runner, compiles BANKRECON, and runs its integration tests on every `push` and `pull_request`. If both steps succeed, the Linux executable is uploaded as a workflow artifact.

The Linux executable produced by GitHub Actions is not a z/OS binary and must not be presented as portable across operating systems.

## IBM z/OS

This version uses path-based file assignments and `LINE SEQUENTIAL`, targeting GnuCOBOL. **IBM compatibility and direct z/OS execution are not certified.** A z/OS port must adapt `FILE-CONTROL`, file organization and dataset attributes, DD names, record lengths, and JCL, then be compiled and tested with the installed Enterprise COBOL version. See `docs/ibm-zos.md`; the JCL files are illustrative templates only.

## Repository layout

```text
BANKRECON/
├── src/BANKRECON.cbl
├── data/                 # Fictional sample data
├── output/               # Generated report
├── tests/                # Integration tests
├── docs/                 # Functional design and z/OS notes
├── jcl/                  # Illustrative JCL templates
├── bin/                  # Compiled executable
├── build.sh
├── run.sh
└── Makefile
```

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

MIT. See `../LICENSE`.
