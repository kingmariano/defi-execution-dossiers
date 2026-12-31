#!/usr/bin/env bash
# EX-321 PandaLand forged withdraw -> authMint -> swap/bridge - guarded launcher.
# Default = DRY-RUN (forge simulation, no broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES. SmartBCH has no known
# private MEV relay, so public RPC broadcast additionally requires
# SMARTBCH_NO_PRIVATE_RELAY_ACK=YES (or supply PRIVATE_RPC_URL for your own node).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  if [[ -z "${PRIVATE_RPC_URL:-}" && "${SMARTBCH_NO_PRIVATE_RELAY_ACK:-}" != "YES" ]]; then
    echo "ABORT: SmartBCH has no known private MEV relay; set PRIVATE_RPC_URL or explicitly SMARTBCH_NO_PRIVATE_RELAY_ACK=YES" >&2; exit 2
  fi
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (SmartBCH RPC, chain id 10000)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "10000" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 10000 (SmartBCH mainnet)" >&2; exit 2; }

GAME=0x549031e9bf4d7815da3b308bb0b6c47d57772ba4
PDA=0x288b6ca2efcf39c9b68052b0088a0cb3f3d3b5f2
SEED_HEX="$(cast storage "$GAME" 5 --rpc-url "$RPC_URL")"
SEED="$(cast to-dec "$SEED_HEX")"
if [[ "$SEED" != "180303" ]]; then echo "ABORT: game seed slot5 is $SEED, expected 180303" >&2; exit 2; fi
TOTAL="$(cast call "$PDA" 'totalSupply()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
MAX="$(cast call "$PDA" 'getMaxSupply()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
python3 - "$TOTAL" "$MAX" "$SEED" <<'PY'
import sys
t=int(sys.argv[1]); m=int(sys.argv[2]); seed=int(sys.argv[3])
cap=m-t
if cap<=0:
    print(f"ABORT: PDA cap exhausted total={t} max={m}", file=sys.stderr); sys.exit(2)
amt=cap*9//10
print(f"Preflight: chain=10000 seed={seed} totalSupply={t} maxSupply={m} cap={cap} amount={amt} fundMint={amt//9} tokenId={seed+1}")
PY
echo "Optional exit quote: MIST PDA/WBCH pair then BenSwap WBCH/bbUSDT pair then BenSwap bridge -> BSC USDT."

if [[ "$MODE" == "broadcast" ]]; then
  RPC_BROADCAST="${PRIVATE_RPC_URL:-$RPC_URL}"
  echo "LIVE BROADCAST MODE via configured SmartBCH RPC; no keys will be printed."
  forge script BroadcastForgedWithdraw.s.sol --rpc-url "$RPC_BROADCAST" --legacy --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  forge script BroadcastForgedWithdraw.s.sol --rpc-url "$RPC_URL" --legacy -vvvv
fi
