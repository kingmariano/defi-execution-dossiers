#!/usr/bin/env bash
# EX-320 PancakeSwap Lottery V1 multiClaim duplicate - guarded launcher.
# Default = DRY-RUN (forge simulation, no broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL
# (BSC private route, e.g. bloXroute BSC Protect / 48Club validator private RPC).
# NOTE: NO-GO for a fresh attacker. Script aborts unless the sender owns an
# unclaimed winning V1 ticket (ERC-721 ownerOf check enforced by the contract).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (BSC private RPC / bloXroute Protect)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (BSC mainnet RPC)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "56" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 56 (BSC mainnet)" >&2; exit 2; }

TICKET_ID="${TICKET_ID:-2176941}"
COPIES="${COPIES:-84}"
export TICKET_ID COPIES
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY" | tr '[:upper:]' '[:lower:]')"
V1=0x3C3f2049cc17C136a604bE23cF7E42745edf3b91
NFT=0x5e74094cd416f55179dbd0e45b1a8ed030e396a1
CAKE=0x0e09fabb73bd3ade0a17ecc321fd13a19e81ce82
OWNER_RAW="$(cast call "$NFT" 'ownerOf(uint256)(address)' "$TICKET_ID" --rpc-url "$RPC_URL")"
OWNER="$(echo "$OWNER_RAW" | awk '{print tolower($1)}')"
if [[ "$OWNER" != "$SENDER" ]]; then
  echo "ABORT: caller $SENDER is not owner $OWNER of ticket $TICKET_ID (multiClaim reverts 'not from owner')" >&2
  exit 2
fi
CLAIMED="$(cast call "$NFT" 'getClaimStatus(uint256)(bool)' "$TICKET_ID" --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$CLAIMED" == "false" ]] || { echo "ABORT: ticket $TICKET_ID already claimed ($CLAIMED)" >&2; exit 2; }
REWARD="$(cast call "$V1" 'getRewardView(uint256)(uint256)' "$TICKET_ID" --rpc-url "$RPC_URL" | awk '{print $1}')"
BAL="$(cast call "$CAKE" 'balanceOf(address)(uint256)' "$V1" --rpc-url "$RPC_URL" | awk '{print $1}')"
python3 - "$REWARD" "$COPIES" "$BAL" "$TICKET_ID" <<'PY'
import sys
r=int(sys.argv[1]); k=int(sys.argv[2]); b=int(sys.argv[3]); t=sys.argv[4]
if r<=0 or k<1 or r*k>b:
    print(f"ABORT: reward={r} copies={k} total={r*k} V1_CAKE={b}", file=sys.stderr); sys.exit(2)
print(f"Preflight: chain=56 owner_ok=true ticket={t} reward={r} copies={k} total={r*k} <= V1_CAKE={b}")
PY

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "56" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 56" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via configured private BSC RPC; no keys will be printed."
  forge script BroadcastMultiClaim.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  forge script BroadcastMultiClaim.s.sol --rpc-url "$RPC_URL" -vvvv
fi
