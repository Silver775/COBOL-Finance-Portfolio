#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
for app in BANKRECON PAYGUARD CLAIMTRACK SEPACHECK INTACCR LOANSCH LIMITMON STLMTNET TAXWITH ARAGING FEEBILL ECLPROV CASHFLOW; do
  (cd "$ROOT/$app" && bash ./build.sh)
done

# Pruebas de integración de cada aplicacion.
for app in BANKRECON PAYGUARD CLAIMTRACK SEPACHECK INTACCR LOANSCH LIMITMON STLMTNET TAXWITH ARAGING FEEBILL ECLPROV CASHFLOW; do
  (cd "$ROOT/$app" && bash "./tests/test_$(echo "$app" | tr '[:upper:]' '[:lower:]').sh")
done
