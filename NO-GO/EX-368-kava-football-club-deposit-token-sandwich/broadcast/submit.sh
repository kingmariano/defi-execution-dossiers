#!/usr/bin/env bash
# EX-368 Kava Football Club depositToken sandwich - guarded launcher.
# VERDICT NO-GO: requires a third-party public victim depositToken tx. Without a victim
# the round trip loses ~$27.54 per 500 USDT; self-manufactured trigger loses ~$115.62.
# Default = DRY-RUN fork simulation. Live broadcast is double-gated and requires an
# observed VICTIM_TX_HASH; Kava EVM has no private mempool/bundle.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi

RPC_URL="${KAVA_RPC_URL:-${RPC_URL:-}}"
[[ -n "$RPC_URL" ]] || { echo "ABORT: set KAVA_RPC_URL or RPC_URL to a Kava EVM RPC (chain id 2222)" >&2; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (read from env only; never commit it)" >&2; exit 2; }

EC_IMPL=0x62aC688aa6A6937A2f728E9baC0c6154824E1994
EXPECTED_CODEHASH=0x01d815f55a25f0ea4c92bfca429efa7300f4860086bb114b8b294e3adfe7bb67

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "2222" ]] || { echo "ABORT: RPC chain id $CHAIN_ID != 2222 (Kava EVM)" >&2; exit 2; }
CODEHASH="$(cast keccak "$(cast code "$EC_IMPL" --rpc-url "$RPC_URL")")"
[[ "$CODEHASH" == "$EXPECTED_CODEHASH" ]] || { echo "ABORT: EventCenter implementation codehash changed: $CODEHASH" >&2; exit 2; }
RES="$(cast call 0xa3c6a2f6d67354f43A0b5eC9E46467822750968C 'getReserves()(uint112,uint112,uint32)' --rpc-url "$RPC_URL")"
echo "EX-368 preflight: chain=2222 EC_impl_codehash=$CODEHASH pair_reserves=$RES"

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ "${ACKNOWLEDGE_VICTIM_DEPENDENCY:-}" == "YES" ]] || { echo "ABORT: NO-GO; requires ACKNOWLEDGE_VICTIM_DEPENDENCY=YES and an observed victim tx" >&2; exit 2; }
  [[ -n "${VICTIM_TX_HASH:-}" ]] || { echo "ABORT: set VICTIM_TX_HASH of an observed public EventCenter.depositToken victim tx" >&2; exit 2; }
  [[ -n "${STEP_CODE:-}" ]] || { echo "ABORT: set STEP_CODE=deploy|front|back" >&2; exit 2; }
  echo "LIVE BROADCAST MODE (Kava EVM has no private mempool; front/back are separate public txs)."
  DRY_RUN=0 CONFIRM_BROADCAST=YES forge script script/Sandwich.s.sol:SandwichScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: pinned fork test + preflight script; no transaction will be broadcast."
  forge test --fork-url "$RPC_URL" --fork-block-number 24179200 -vv
  DRY_RUN=1 forge script script/Sandwich.s.sol:SandwichScript --rpc-url "$RPC_URL" -vv
fi
