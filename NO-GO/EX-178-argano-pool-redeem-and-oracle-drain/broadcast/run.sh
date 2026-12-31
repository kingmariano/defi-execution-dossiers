#!/usr/bin/env bash
set -euo pipefail
# EX-178 Argano guarded runner. Default = DRY-RUN simulation only (no broadcast).
# Usage:
#   ./run.sh status                    # read-only live preflight
#   ./run.sh simulate                  # default; full fork simulation (no key needed)
#   ./run.sh stage <1..10>             # dry-run one broadcast stage (requires PRIVATE_KEY)
#   ./run.sh stage <1..10> --broadcast # REAL broadcast; requires CONFIRM_BROADCAST=YES + PRIVATE_RPC_URL
# Never place key values in files; keys are read from environment only.

HERE="$(cd "$(dirname "$0")" && pwd)"
CHAIN_ID="137"
CMD="${1:-simulate}"
STAGE="${2:-}"
FLAG="${3:-}"
POOL_U1="0xc477EB0071f9BB9cf17b6364d5d2b9EE4540e8F5"
POOL_U2="0x941256B916aDD1e0939C955c5c621768F83E5ed0"
POOL_B="0x9341755A2DC178c1278B5cB701e8436187c1A881"
USDT="0xc2132D05D31c914a87C6611C10748AEb04B58e8F"
WBTC="0x1BFD67037B42Cf73acF2047067bd4F2C47D9BfD6"
TREAS_U="0x9ad9960C788a5345ac37bE638a5593b8e00f8982"

usage() { echo "Usage: $0 [status|simulate|stage <1..10>] [--broadcast]"; }
[[ "$CMD" == "--help" || "$CMD" == "-h" ]] && { usage; exit 0; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env not set" >&2; exit 2; }
RPC_CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$RPC_CHAIN" == "$CHAIN_ID" ]] || { echo "ABORT: RPC_URL chain id $RPC_CHAIN != $CHAIN_ID" >&2; exit 3; }

preflight() {
  local p1 p2 pb bal_usdt bal_wbtc bal_b paused1 paused2
  p1="$(cast call "$POOL_U1" 'migrated()(bool)' --rpc-url "$RPC_URL")"
  p2="$(cast call "$POOL_U2" 'migrated()(bool)' --rpc-url "$RPC_URL")"
  pb="$(cast call "$POOL_B" 'migrated()(bool)' --rpc-url "$RPC_URL")"
  paused1="$(cast call "$POOL_U1" 'mint_paused()(bool)' --rpc-url "$RPC_URL")"
  paused2="$(cast call "$POOL_U2" 'mint_paused()(bool)' --rpc-url "$RPC_URL")"
  bal_usdt="$(cast call "$USDT" 'balanceOf(address)(uint256)' "$POOL_U2" --rpc-url "$RPC_URL" | awk '{print $1}')"
  bal_wbtc="$(cast call "$WBTC" 'balanceOf(address)(uint256)' "$POOL_B" --rpc-url "$RPC_URL" | awk '{print $1}')"
  bal_b="$(cast call "$USDT" 'balanceOf(address)(uint256)' "$POOL_U1" --rpc-url "$RPC_URL" | awk '{print $1}')"
  echo "chain=137 poolU1_USDT_raw=$bal_b poolU2_USDT_raw=$bal_usdt poolB_WBTC_sats=$bal_wbtc migrated=$p1/$p2/$pb mint_paused=$paused1/$paused2"
  [[ "$p1" == "false" && "$p2" == "false" && "$pb" == "false" ]] || { echo "ABORT: pool migrated" >&2; exit 4; }
  [[ "$paused1" == "false" && "$paused2" == "false" ]] || { echo "ABORT: pool paused" >&2; exit 4; }
  [[ "$bal_b" -gt 1000 && "$bal_usdt" -gt 1000 && "$bal_wbtc" -gt 1 ]] || { echo "ABORT: target pool collateral below dust threshold" >&2; exit 4; }
}

if [[ "$CMD" == "status" ]]; then preflight; echo "status only; no tx built or broadcast"; exit 0; fi

if [[ "$CMD" == "simulate" ]]; then
  preflight
  echo "DRY-RUN full fork simulation (no broadcast, no key needed)"
  (cd "$HERE" && DRY_RUN=1 RPC_URL="$RPC_URL" forge script script/Execute.s.sol -vv)
  exit 0
fi

if [[ "$CMD" != "stage" || -z "$STAGE" ]]; then usage; exit 2; fi
[[ "$STAGE" =~ ^([1-9]|10)$ ]] || { echo "ABORT: STAGE must be 1..10" >&2; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env not set" >&2; exit 5; }
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
preflight
echo "stage=$STAGE sender=$SENDER dry_run=$([[ "$FLAG" == "--broadcast" ]] && echo false || echo true)"
if [[ "$FLAG" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private route; e.g. bloXroute)" >&2; exit 8; }
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "$CHAIN_ID" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $CHAIN_ID" >&2; exit 3; }
  echo "BROADCAST stage $STAGE via private RPC..."
  (cd "$HERE" && DRY_RUN=0 STAGE="$STAGE" PRIVATE_KEY="$PRIVATE_KEY" RPC_URL="$PRIVATE_RPC_URL" forge script script/Execute.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv)
else
  echo "DRY-RUN stage $STAGE simulation only (use --broadcast + CONFIRM_BROADCAST=YES to send)"
  (cd "$HERE" && DRY_RUN=0 STAGE="$STAGE" PRIVATE_KEY="$PRIVATE_KEY" RPC_URL="$RPC_URL" forge script script/Execute.s.sol --rpc-url "$RPC_URL" -vv)
fi
