# Changelog — BANKRECON

## 0.4.0 — Robustness review: field-length validation

- Raw fields are now unpacked into wide working areas before validation. IDs longer than 20 characters and references longer than 30 are rejected as `INVALID_ROW` instead of being silently truncated and treated as valid operations.
- The record is trimmed of trailing padding before `UNSTRING`, so the last field's actual length is validated correctly; empty lines are rejected cleanly.
- `BANK_ONLY`/matched rows and `CORE_ONLY` rows now share a single report-row formatter.
- Invalid-record storage was widened to 512 characters to match the report buffer and remove a possible-truncation warning.
- Build scripts and Makefiles enable `-Wextra` with obsolete/terminator warnings disabled; builds are warning-free under GnuCOBOL 3.2.0.
- Integration tests no longer depend on `seq`, avoid Bash portability gaps, and cover overlong identifiers and references on both sources.
- Verified locally with GnuCOBOL 3.2.0 (64-bit MSYS2 build); IBM z/OS compatibility remains unvalidated.

## 0.3.0 — Portfolio hardening

- Replaced one-to-one line matching with operation-level net aggregation.
- Added signed amounts and reversal handling.
- Added multi-component reconciliation status for residual differences.
- Added exact duplicate-line detection while preserving distinct components.
- Added calendar-date validation, including leap years, and strict signed amount format.
- Added invalid-record details, arithmetic overflow checks, and fail-closed capacity handling.
- Clear the previous report at the start of each run to prevent stale output after a failed batch.
- Added bilingual project documentation and GitHub Actions compilation/integration tests.
- Clarified that z/OS files are migration notes/templates, not a validated IBM build.
