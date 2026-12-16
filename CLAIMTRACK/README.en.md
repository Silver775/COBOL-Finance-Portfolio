# CLAIMTRACK

**[Leer la documentación en español](README.md)**

**Batch claims and chargeback tracking**

CLAIMTRACK processes claim cases from a pipe-delimited input file, validates fields and dates, calculates the time remaining until the due date, and writes a report classifying each case.

## Classifications

| Classification | Rule |
|---|---|
| `CLOSED` | Business status is `CLOSED`; no due-date alert is raised. |
| `OVERDUE` | An open case has a due date earlier than the processing date. |
| `DUE_SOON` | An open case is due between today and the next five calendar days, inclusive. |
| `OPEN` | An open case has more than five days remaining. |
| `INVALID_DATE` | The opening or due date is not a valid calendar date. |
| `INVALID_RECORD` | The record structure, field lengths, status, or date relationship is invalid. |

The processing date comes from `CURRENT-DATE`. Dates are validated before calling `INTEGER-OF-DATE`, preventing impossible numeric dates from reaching the date conversion function.

## Requirements

- GNU/Linux.
- GnuCOBOL and the `cobc` compiler.
- Bash and standard GNU utilities to run the test suite.

## Build and run

From this directory:

```bash
./build.sh
./run.sh
```

Or use Make:

```bash
make build
make run
make test
```

The executable is created at `bin/CLAIMTRACK`. The report is written to `output/claims_status.dat`.

## Input format

File: `data/claims.dat`

Each line must contain exactly six fields and no header:

```text
CLAIM_ID|TRANSACTION_ID|OPEN_DATE|DUE_DATE|STATUS|REASON_CODE
```

| Field | Maximum length | Rule |
|---|---:|---|
| `CLAIM_ID` | 20 | Required |
| `TRANSACTION_ID` | 24 | Required |
| `OPEN_DATE` | 8 | Required, `YYYYMMDD`, valid calendar date |
| `DUE_DATE` | 8 | Required, `YYYYMMDD`, valid calendar date and not earlier than `OPEN_DATE` |
| `STATUS` | 12 | `OPEN` or `CLOSED` |
| `REASON_CODE` | 30 | Required |

Sample data is fictional. The program accepts input lines up to 512 characters. Records with an incorrect number of separators, empty fields, excessive field lengths, an unsupported status, or invalid dates are reported as invalid without stopping the batch. For invalid records, identifiers are truncated to the report column width (20 and 24 characters) to preserve traceability without breaking the layout.

## Output report

The report contains a header and one line per input record:

```text
CLAIM_ID|TRANSACTION_ID|CLASSIFICATION|DAYS_TO_DUE|REASON
```

For valid records, `REASON` contains the received `REASON_CODE`. For invalid records, `DAYS_TO_DUE` is set to zero and `REASON` contains the validation diagnostic (for example `EXPECTED_6_FIELDS`, `TOO_MANY_FIELDS`, `INVALID_DUE_DATE`, or `FIELD_LENGTH_OR_EMPTY`). The console summary displays totals for each classification and invalid records.

## Tests

Run `make test`. The suite creates date-relative test cases for overdue, due-soon, open, closed, impossible dates, malformed structure, inconsistent date order, invalid reasons, overlong identifiers, and an empty input file. It also verifies that invalid rows retain their identifiers truncated to the report column width and include the validation diagnostic. The script restores the original sample data when it exits.

## IBM z/OS adaptation

The included source uses GnuCOBOL-specific file assignments (`ASSIGN TO "path"`). See `docs/ibm-zos.md` and the sample JCL members. File assignments must be adapted to DD names and the organization, record format, and record lengths must be aligned with the target installation. The JCL files are templates, not evidence of a z/OS build.

## Scope and limitations

This project is a technical batch-processing demonstration. It does not implement actual card-scheme contractual rules, business-day calendars, holidays, reason-specific SLAs, evidence management, immutable audit, DB2 persistence, encryption, access control, or issuer/acquirer integration. The five-day threshold is illustrative and should be configurable before any real-world use.

All sample data is fictional. This is not a production-ready banking or chargeback management system.

## License

MIT. See `../LICENSE` at the portfolio root.
