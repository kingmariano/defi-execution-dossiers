#!/usr/bin/env bash
# EX-242 guarded launcher. Default = dry-run simulation. NO-GO dust package (<$5).
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2
fi
: "${RPC_URL:?set RPC_URL to Polygon mainnet RPC}"
: "${RECIPIENT:?set RECIPIENT to your receiving address}"
EXPECTED_CHAIN=137
OLD_SWAP=0xc6C4013D6f7D4313634798D6E516ef72D1912915
OLD_LIMIT=0x34fF34C39DE27Cabf1Ed8976C3C7D4E2d6bb7C3F
OLD_HASH=0x911e06118206df29c1f095781702d3c841c8fec7b346d621f15ec7e79703c7ea
chain_id=$(cast chain-id --rpc-url "$RPC_URL")
[[ "$chain_id" == "$EXPECTED_CHAIN" ]] || { echo "ABORT: chain id $chain_id != $EXPECTED_CHAIN" >&2; exit 1; }
latest=$(cast block-number --rpc-url "$RPC_URL")
code=$(cast code "$OLD_SWAP" --rpc-url "$RPC_URL")
hash=$(cast keccak "$code")
[[ "$hash" == "$OLD_HASH" ]] || { echo "ABORT: old router code hash changed: $hash" >&2; exit 1; }
limit_code=$(cast code "$OLD_LIMIT" --rpc-url "$RPC_URL")
limit_bytes=$(( (${#limit_code} - 2) / 2 ))
[[ "$limit_bytes" == "15581" ]] || { echo "ABORT: old limit router code size changed: $limit_bytes" >&2; exit 1; }
echo "EX-242 preflight chain=$chain_id latest_block=$latest old_swap=$OLD_SWAP old_limit=$OLD_LIMIT code_ok=true"
echo "WARNING: NO-GO package. Fresh verified gross <= \$0.505; net all-in ~\$0.444 (<\$5); one-shot mutable approvals."
if [[ "$MODE" == "--dry-run" ]]; then
  DRY_RUN=1 RPC_URL="$RPC_URL" RECIPIENT="$RECIPIENT" forge script script/EX242Drain.s.sol:EX242Drain --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete; no transaction broadcast."
  exit 0
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY env for --broadcast}"
[[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX242" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX242" >&2; exit 1; }
[[ "${ACKNOWLEDGE_NO_GO:-}" == "YES_I_ACCEPT_SUB5_PROFIT" ]] || { echo "ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_PROFIT" >&2; exit 1; }
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
bchain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
[[ "$bchain" == "$EXPECTED_CHAIN" ]] || { echo "ABORT: broadcast RPC chain $bchain != $EXPECTED_CHAIN" >&2; exit 1; }
DRY_RUN=0 RPC_URL="$RPC_URL" RECIPIENT="$RECIPIENT" forge script script/EX242Drain.s.sol:EX242Drain --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
echo "Broadcast submitted. Verify drained token balances at RECIPIENT; swap non-stables to USDC and bridge via LI.FI/CCTP."
