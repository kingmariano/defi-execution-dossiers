#!/usr/bin/env bash
# EX-138 Punk.Coffee cooperative reproduction runner.
# Default: DRY-RUN proof only (pranks STALE locally; needs no key; NO-GO package).
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
RPC="${RPC_URL:-https://bsc-dataseed.binance.org}"

if [[ "$MODE" == "--broadcast" ]]; then
  : "${PRIVATE_KEY:?Set PRIVATE_KEY (fresh share recipient) in env}"
  [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "REFUSING: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
  forge script script/PunkCooperative.s.sol:ClaimFresh --rpc-url "$RPC" --broadcast --slow -vvvv
elif [[ "$MODE" == "--holder-transfer" ]]; then
  : "${STALE_HOLDER_PRIVATE_KEY:?Holder key required; package does NOT have it}"
  : "${RECIPIENT:?RECIPIENT env required}"
  [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "REFUSING: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
  forge script script/PunkCooperative.s.sol:TransferStale --rpc-url "$RPC" --broadcast --slow -vvvv
else
  CONFIRM_BROADCAST=NO forge script script/PunkCooperative.s.sol:ClaimFresh --rpc-url "$RPC" -vvvv
fi
