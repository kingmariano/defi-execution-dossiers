#!/usr/bin/env bash
# Guarded entrypoint for EX-05 (XION unordered-tx replay).
# Default is DRY-RUN. Broadcasting requires CONFIRM_BROADCAST=YES and --broadcast.
# Required env names: XION_RPC_URL, XION_REST_URL, and either TX_FILE/TX_B64
# for replay, or XION_PRIVATE_KEY for signing a new unordered tx (cosmos-style).
# No key or RPC secret is stored in this file.
set -euo pipefail

MODE="${1:-replay}"   # replay | sign
shift || true

: "${XION_RPC_URL:=https://rpc.xion-mainnet-1.burnt.com}"
: "${XION_REST_URL:=https://api.xion-mainnet-1.burnt.com}"
export XION_RPC_URL XION_REST_URL

# --- chain-id preflight ---
CHAIN=$(curl -sS --max-time 20 "${XION_RPC_URL}/status" | jq -r '.result.node_info.network // empty')
if [[ "$CHAIN" != "xion-mainnet-1" ]]; then
  echo "ABORT: chain-id '${CHAIN}' != xion-mainnet-1" >&2
  exit 3
fi
# --- live build preflight ---
APP=$(curl -sS --max-time 20 "${XION_REST_URL}/cosmos/base/tendermint/v1beta1/node_info" | jq -r '.application_version.version // empty')
SDK=$(curl -sS --max-time 20 "${XION_REST_URL}/cosmos/base/tendermint/v1beta1/node_info" | jq -r '.application_version.cosmos_sdk_version // empty')
PLAN=$(curl -sS --max-time 20 "${XION_REST_URL}/cosmos/upgrade/v1beta1/current_plan" | jq -c '.plan // empty')
echo "preflight: chain=xion-mainnet-1 app=${APP} sdk=${SDK} upgrade_plan=${PLAN:-null}"
if [[ "$APP" != "v34.0.0-sec" || "$SDK" != "v0.55.2-rc1-xion.1" || -n "$PLAN" ]]; then
  echo "ABORT: live node is not the vulnerable v34.0.0-sec / v0.55.2-rc1-xion.1 build with no upgrade plan" >&2
  exit 4
fi

# --- confirmation gate ---
BROADCAST_FLAG=""
if [[ "${CONFIRM_BROADCAST:-}" == "YES" && "${2:-}" == "--broadcast" ]]; then
  BROADCAST_FLAG="--broadcast"
elif [[ "${CONFIRM_BROADCAST:-}" == "YES" && "${1:-}" == "--broadcast" ]]; then
  BROADCAST_FLAG="--broadcast"
fi
if [[ "${1:-}" == "--broadcast" || "${2:-}" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "ABORT: --broadcast requested without CONFIRM_BROADCAST=YES" >&2
    exit 7
  fi
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "$MODE" == "replay" ]]; then
  # Pass through only safe args; default dry-run. Example:
  #   TX_FILE=/path/to/tx.b64 ./run.sh replay
  #   CONFIRM_BROADCAST=YES TX_B64=... ./run.sh replay --broadcast
  exec python3 "${SCRIPT_DIR}/replay_unordered_tx.py" --rpc-url "$XION_RPC_URL" --rest-url "$XION_REST_URL" "$@"
elif [[ "$MODE" == "sign" ]]; then
  exec python3 "${SCRIPT_DIR}/sign_unordered_tx.py" --rpc-url "$XION_RPC_URL" --rest-url "$XION_REST_URL" "$@"
else
  echo "usage: $0 {replay|sign} [args...] [--broadcast]" >&2
  exit 64
fi
