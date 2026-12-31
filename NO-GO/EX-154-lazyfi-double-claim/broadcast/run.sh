#!/usr/bin/env bash
# EX-154 LazyFi — guarded runner. Default: dry-run (no signing/broadcast).
# Broadcast only after npm install and ONLY with CONFIRM_BROADCAST=YES + LAZYFI_DATA/LAZYFI_SIGNATURE + NEAR_PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" -eq 0 ]; then
  exec node lazyfi_double_claim.js --dry-run
else
  exec node lazyfi_double_claim.js "$@"
fi
