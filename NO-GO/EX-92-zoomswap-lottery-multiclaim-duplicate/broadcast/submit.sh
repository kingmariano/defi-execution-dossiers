#!/usr/bin/env bash
# EX-92 ZoomSwap multiClaim duplicate - guarded launcher.
# Default = DRY-RUN (forge simulation, no broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES; IoTeX has no known
# private MEV relay, so public RPC broadcast additionally requires
# IOTEX_NO_PRIVATE_RELAY_ACK=YES (or supply PRIVATE_RPC_URL for a private node).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  if [[ -z "${PRIVATE_RPC_URL:-}" && "${IOTEX_NO_PRIVATE_RELAY_ACK:-}" != "YES" ]]; then
    echo "ABORT: IoTeX has no known private MEV relay; set PRIVATE_RPC_URL or explicitly IOTEX_NO_PRIVATE_RELAY_ACK=YES" >&2; exit 2
  fi
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (IoTeX mainnet RPC, e.g. https://babel-api.mainnet.iotex.io)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "4689" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 4689 (IoTeX mainnet)" >&2; exit 2; }

TICKET_ID="${TICKET_ID:-527}"
COPIES="${COPIES:-40}"
export TICKET_ID COPIES
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY" | tr '[:upper:]' '[:lower:]')"
LOTTERY=0x743eAE3D00CA22d62276D245689f8a11257265a7
NFT=0x68F4a9DC347A4325f15de0827591490AdD811b9a
ZM=0xf87aED04889a1dd0159d9C22B0D57b345Ab16dDD
OWNER_RAW="$(cast call "$NFT" 'ownerOf(uint256)(address)' "$TICKET_ID" --rpc-url "$RPC_URL")"
OWNER="$(echo "$OWNER_RAW" | awk '{print tolower($1)}')"
if [[ "$OWNER" != "$SENDER" ]]; then
  echo "ABORT: caller $SENDER is not owner $OWNER of ticket $TICKET_ID (multiClaim reverts 'not from owner')" >&2
  exit 2
fi
CLAIMED="$(cast call "$NFT" 'claimInfo(uint256)(bool)' "$TICKET_ID" --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$CLAIMED" == "false" ]] || { echo "ABORT: ticket $TICKET_ID already claimed ($CLAIMED)" >&2; exit 2; }
REWARD="$(cast call "$LOTTERY" 'getRewardView(uint256)(uint256)' "$TICKET_ID" --rpc-url "$RPC_URL" | awk '{print $1}')"
BAL="$(cast call "$ZM" 'balanceOf(address)(uint256)' "$LOTTERY" --rpc-url "$RPC_URL" | awk '{print $1}')"
python3 - "$REWARD" "$COPIES" "$BAL" "$TICKET_ID" <<'PY'
import sys
r=int(sys.argv[1]); k=int(sys.argv[2]); b=int(sys.argv[3]); t=sys.argv[4]
if r<=0 or k<1 or r*k>b:
    print(f"ABORT: reward={r} copies={k} total={r*k} lotteryZM={b}", file=sys.stderr); sys.exit(2)
print(f"Preflight: chain=4689 owner_ok=true ticket={t} reward={r} copies={k} total={r*k} <= lotteryZM={b}")
PY

if [[ "$MODE" == "broadcast" ]]; then
  RPC_BROADCAST="${PRIVATE_RPC_URL:-$RPC_URL}"
  echo "LIVE BROADCAST MODE via configured RPC; no keys will be printed."
  forge script BroadcastMultiClaim.s.sol --rpc-url "$RPC_BROADCAST" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  forge script BroadcastMultiClaim.s.sol --rpc-url "$RPC_URL" -vvvv
fi
