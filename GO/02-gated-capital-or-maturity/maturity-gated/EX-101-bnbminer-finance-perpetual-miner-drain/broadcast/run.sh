#!/usr/bin/env bash
set -euo pipefail

# Guarded BNBMiner runner. Default is DRY-RUN (forge simulation only).
# Usage: ./run.sh [status|buy|sell] [--broadcast]
# Required env: RPC_URL (BSC read RPC). For buy/sell dry-run & broadcast: PRIVATE_KEY.
# Broadcast additionally requires CONFIRM_BROADCAST=YES and PRIVATE_RPC_URL (private/sequencer route).
# Never place key values in files; values are read from environment only.

MODE="${1:-status}"
BROADCAST_FLAG="${2:-}"
HERE="$(cd "$(dirname "$0")" && pwd)"
MINER="0xce93F9827813761665CE348e33768Cb1875a9704"
CHAIN_ID="56"
BUY_AMOUNT_WEI="${BUY_AMOUNT_WEI:-329000000000000000}"

usage() {
  cat <<EOF
Usage: $0 [status|buy|sell] [--broadcast]
Env: RPC_URL (required), PRIVATE_KEY (buy/sell), BUY_AMOUNT_WEI (default 329000000000000000),
     CONFIRM_BROADCAST=YES + PRIVATE_RPC_URL (only with --broadcast).
Default mode is read-only simulation/dry-run; no transaction is broadcast.
EOF
}

if [[ "${MODE}" == "--help" || "${MODE}" == "-h" ]]; then usage; exit 0; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "ABORT: RPC_URL env not set" >&2; exit 2; fi

RPC_CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$RPC_CHAIN" != "$CHAIN_ID" ]]; then echo "ABORT: RPC_URL chain id $RPC_CHAIN != $CHAIN_ID" >&2; exit 3; fi

preflight_state() {
  local initialized market bal
  initialized="$(cast call "$MINER" 'initialized()(bool)' --rpc-url "$RPC_URL")"
  market="$(cast call "$MINER" 'marketEggs()(uint256)' --rpc-url "$RPC_URL")"
  bal="$(cast balance "$MINER" --rpc-url "$RPC_URL")"
  echo "chain=56 contract=$MINER initialized=$initialized marketEggs=$market contractBalanceWei=$bal"
  if [[ "$initialized" != "true" ]]; then echo "ABORT: BNBMiner not initialized" >&2; exit 4; fi
  if [[ "$market" == "0" ]]; then echo "ABORT: marketEggs=0" >&2; exit 4; fi
}

if [[ "$MODE" == "status" ]]; then
  preflight_state
  echo "status only; no tx built or broadcast"
  exit 0
fi

if [[ "$MODE" != "buy" && "$MODE" != "sell" ]]; then usage; exit 2; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env not set" >&2; exit 5; fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
echo "mode=$MODE sender=$SENDER dry_run=$([[ "$BROADCAST_FLAG" == "--broadcast" ]] && echo false || echo true)"
preflight_state

if [[ "$MODE" == "buy" ]]; then
  BAL="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
  python3 - "$BAL" "$BUY_AMOUNT_WEI" <<'PY'
import sys
bal=int(sys.argv[1]); amt=int(sys.argv[2])
if bal <= amt: print(f"ABORT: sender balance {bal} <= buy amount {amt} (plus gas)"); sys.exit(6)
print(f"preflight: sender balance {bal} wei >= buy {amt} wei + gas buffer")
PY
  if [[ "$BROADCAST_FLAG" == "--broadcast" ]]; then
    if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
    if [[ -z "${PRIVATE_RPC_URL:-}" ]]; then echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private mempool/route)" >&2; exit 8; fi
    PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
    if [[ "$PRIV_CHAIN" != "$CHAIN_ID" ]]; then echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $CHAIN_ID" >&2; exit 3; fi
    echo "BROADCASTING buy $BUY_AMOUNT_WEI wei via private RPC..."
    BUY_AMOUNT_WEI="$BUY_AMOUNT_WEI" forge script "$HERE/script/Buy.s.sol" --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv
  else
    echo "DRY-RUN simulation only (no broadcast). Use --broadcast + CONFIRM_BROADCAST=YES to send."
    BUY_AMOUNT_WEI="$BUY_AMOUNT_WEI" forge script "$HERE/script/Buy.s.sol" --rpc-url "$RPC_URL" -vv
  fi
else
  EGGS="$(cast call "$MINER" 'getMyEggs()(uint256)' --from "$SENDER" --rpc-url "$RPC_URL")"
  MINERS="$(cast call "$MINER" 'hatcheryMiners(address)(uint256)' "$SENDER" --rpc-url "$RPC_URL")"
  echo "sender miners=$MINERS accrue_eggs_now=$EGGS"
  if [[ "$EGGS" == "0" ]]; then echo "ABORT: getMyEggs()==0 (sellEggs would revert; wait >=30d after lastHatch)" >&2; exit 9; fi
  if [[ "$BROADCAST_FLAG" == "--broadcast" ]]; then
    if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
    if [[ -z "${PRIVATE_RPC_URL:-}" ]]; then echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private mempool/route)" >&2; exit 8; fi
    PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
    if [[ "$PRIV_CHAIN" != "$CHAIN_ID" ]]; then echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $CHAIN_ID" >&2; exit 3; fi
    echo "BROADCASTING sellEggs via private RPC..."
    forge script "$HERE/script/Sell.s.sol" --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv
  else
    echo "DRY-RUN simulation only (no broadcast). Use --broadcast + CONFIRM_BROADCAST=YES to send."
    forge script "$HERE/script/Sell.s.sol" --rpc-url "$RPC_URL" -vv
  fi
fi
