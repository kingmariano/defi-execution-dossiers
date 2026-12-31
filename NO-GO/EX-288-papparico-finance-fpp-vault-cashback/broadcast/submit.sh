#!/usr/bin/env bash
# EX-288 Papparico Finance FPP first-deposit cashback sweep - guarded launcher (Cronos chain id 25).
# Default = DRY-RUN (fork simulation at pinned block; NO broadcast, NO key required).
# Broadcast requires --broadcast + CONFIRM_BROADCAST=YES_BROADCAST_EX-288 + PRIVATE_KEY + PRIVATE_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true
elif [[ "${1:-}" == "--dry-run" ]]; then shift || true
fi
[[ $# -eq 0 ]] || { echo "usage: $0 [--dry-run|--broadcast]" >&2; exit 2; }

RPC_URL="${RPC_URL:-https://evm.cronos.org}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "25" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 25 (Cronos)" >&2; exit 2; }

VAULTS=0x828CC5D75594e4d0D072566cC07F64E863A0d11E
BULLISH=0xB1CF500235dA7DCd457AB5b803D6c94C1A87A234
MERY=0x3b41B27E74Dd366CE27cB389dc7877D4e1516d4d
CORGIAI=0x6b431B8a964BFcf28191b07c91189fF4403957D0
PIN=114731770

# Read-only preflight at the current RPC head (state must still match pinned economics).
MERY_BAL="$(cast call "$MERY" 'balanceOf(address)(uint256)' "$BULLISH" --rpc-url "$RPC_URL" | awk '{print $1}')"
CORG_BAL="$(cast call "$CORGIAI" 'balanceOf(address)(uint256)' "$BULLISH" --rpc-url "$RPC_URL" | awk '{print $1}')"
ID_COUNTER="$(cast call "$VAULTS" 'idCounter()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$MERY_BAL" == "982050000000000000000000" ]] || { echo "ABORT: MERY pool balance changed ($MERY_BAL != 982050e18); re-derive economics" >&2; exit 2; }
[[ "$CORG_BAL" == "62120000000000000000000" ]] || { echo "ABORT: CORGIAI pool balance changed ($CORG_BAL != 62120e18); re-derive economics" >&2; exit 2; }
[[ "$ID_COUNTER" -ge 384 ]] || { echo "ABORT: Vaults idCounter regressed ($ID_COUNTER)" >&2; exit 2; }
echo "Preflight OK: chain=25 MERY_pool=$MERY_BAL CORGIAI_pool=$CORG_BAL idCounter=$ID_COUNTER"

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_BROADCAST_EX-288" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX-288" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required for broadcast (never put it in a file)" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: PRIVATE_RPC_URL env var required (Cronos has no Flashbots; use your own/validator RPC)" >&2; exit 2; }
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "25" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 25" >&2; exit 2; }
  echo "LIVE BROADCAST MODE: NO-GO warning — net at pin is ~$0.82 after bridge/<$5 threshold. Sending via PRIVATE_RPC_URL; key read from env only."
  CONFIRM_BROADCAST=true DRY_RUN=false forge script script/Exploit.s.sol:ExploitScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --gas-limit 60000000 -vv
else
  echo "DRY-RUN MODE: simulating on fork at block $PIN; no transaction signed or broadcast."
  DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript \
    --fork-url "$RPC_URL" --fork-block-number "$PIN" --gas-limit 60000000 -vv
  echo "DRY-RUN COMPLETE: no transaction signed or broadcast."
fi
