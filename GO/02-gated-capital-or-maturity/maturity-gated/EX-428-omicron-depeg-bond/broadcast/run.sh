#!/usr/bin/env bash
# EX-428 Omicron Z2O bond — guarded runner.
# Default: DRY-RUN simulation only (no --broadcast, no signing, no funds moved).
# Keys from env only; never echoed or written.
# Usage:
#   ACTION=DEPOSIT SIM_WARP_TS=1799098103 ./run.sh   # simulate deposit at reset timestamp on fresh fork pin
#   ACTION=SIM_FULL SIM_WARP_TS=1799098103 ./run.sh  # local fork-only: deposit + warp 5d + redeem/exit
#   BROADCAST=yes CONFIRM_BROADCAST=I_UNDERSTAND_EX428_RISK ACTION=DEPOSIT ./run.sh
set -euo pipefail
cd "$(dirname "$0")"

if [ -f ../../../../.env ] && [ "${LOAD_DOTENV:-0}" = "1" ]; then
  set -a; . ../../../../.env; set +a
fi

: "${RPC_URL:?set RPC_URL to Arbitrum One RPC (chainId 42161); do NOT paste key-bearing URLs into files}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in the environment (never in a file or command history)}"

ACTION="${ACTION:-DEPOSIT}"
ACTION_UC="$(printf '%s' "$ACTION" | tr '[:lower:]' '[:upper:]')"
CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN" != "42161" ]; then
  echo "ABORT: RPC_URL chain id is $CHAIN, expected 42161 (Arbitrum One)" >&2
  exit 1
fi

echo "EX-428 verdict GO / maturity_gated: first maturity 2027-01-09T21:28:24Z (reset 2027-01-04T21:28:23Z + 5d vesting)."
echo "ACTION=$ACTION chain=42161"

if [ "${BROADCAST:-no}" = "yes" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_EX428_RISK" ]; then
    echo "ABORT: broadcast requires CONFIRM_BROADCAST=I_UNDERSTAND_EX428_RISK" >&2
    exit 2
  fi
  if [ "$ACTION_UC" = "SIM_FULL" ]; then
    echo "ABORT: SIM_FULL is simulation only (uses vm.warp)" >&2
    exit 2
  fi
  if [ -n "${SIM_WARP_TS:-}" ] || [ -n "${SIM_FUND:-}" ]; then
    echo "ABORT: refuse broadcast with SIM_WARP_TS/SIM_FUND set" >&2
    exit 2
  fi
  if [ "$ACTION_UC" = "DEPOSIT" ]; then
    # Live abort unless both bonds are at price floor 100 right now.
    P1="$(cast call 0xF4455Aa7447Bc4aC127E3593eAAEfE109Ede6f1a 'bondPrice()(uint256)' --rpc-url "$RPC_URL" 2>/dev/null || echo 0)"
    P2="$(cast call 0x490b7e951692A1e81017d9Cef82876d2894d7c49 'bondPrice()(uint256)' --rpc-url "$RPC_URL" 2>/dev/null || echo 0)"
    if [ "$P1" != "100" ] || [ "$P2" != "100" ]; then
      echo "ABORT: gate not open (BondMIM price=$P1, BondLP price=$P2; need both 100)" >&2
      exit 3
    fi
  fi
  echo "WARNING: broadcasting live. This is irreversible; verify state at reset and pool liquidity."
  ACTION="$ACTION" forge script script/OmicronOps.s.sol:OmicronOps --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no --broadcast). Simulating on local fork pin 538201423; no tx will be signed or sent."
  # Run at the pinned state; SIM_FUND funds operator locally, SIM_WARP_TS advances local timestamp only.
  SIM_FUND="${SIM_FUND:-1}" ACTION="$ACTION_UC" forge script script/OmicronOps.s.sol:OmicronOps \
    --rpc-url "$RPC_URL" --fork-block-number 538201423 --skip-simulation -vvvv
fi
