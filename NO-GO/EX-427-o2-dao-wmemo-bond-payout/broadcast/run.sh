#!/usr/bin/env bash
# EX-427 O2 DAO wMEMO bond — guarded runner.
# Default: DRY-RUN simulation only (no --broadcast, no signing, no funds moved).
# Keys are read from env only and never echoed. Do not put keys or key-bearing URLs in files.
set -euo pipefail
cd "$(dirname "$0")"

if [ -f ../../../../.env ] && [ "${LOAD_DOTENV:-0}" = "1" ]; then
  set -a; . ../../../../.env; set +a
fi

: "${RPC_URL:?set RPC_URL to Avalanche C-Chain RPC (chainId 43114); do NOT paste key-bearing URLs into files}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in the environment (never in a file or command history)}"

ACTION="${ACTION:-DEPOSIT}"
CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN" != "43114" ]; then
  echo "ABORT: RPC_URL chain id is $CHAIN, expected 43114 (Avalanche C-Chain)" >&2
  exit 1
fi

echo "EX-427 verdict is NO-GO (max gross ~\$0.52; net <\$5; bridge from ETH treasury negative)."
echo "ACTION=$ACTION chain=43114"

if [ "${BROADCAST:-no}" = "yes" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_EX427_IS_NO_GO" ]; then
    echo "ABORT: broadcast requires CONFIRM_BROADCAST=I_UNDERSTAND_EX427_IS_NO_GO" >&2
    exit 2
  fi
  if [ -n "${SIM_WARP_TS:-}" ] || [ -n "${SIM_FUND:-}" ]; then
    echo "ABORT: refuse broadcast with SIM_WARP_TS/SIM_FUND set" >&2
    exit 2
  fi
  echo "WARNING: broadcasting a NO-GO package. Prefer auditing only."
  forge script script/O2Ops.s.sol:O2Ops --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no --broadcast). Simulating on local fork state; no transactions will be signed or sent."
  # Local simulation funding so a zero-balance operator fork can complete; harmless without --broadcast.
  SIM_FUND="${SIM_FUND:-1}" forge script script/O2Ops.s.sol:O2Ops --rpc-url "$RPC_URL" --fork-block-number 104491246 --skip-simulation -vvvv
fi
