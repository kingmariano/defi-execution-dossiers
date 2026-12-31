#!/usr/bin/env bash
# EX-301 private-mempool submission wrapper for Polygon (chain id 137).
# The exploit is ONE atomic contract-creation tx (TetuAtomicDeployer constructor).
# On Polygon: use Polygon Private Mempool (official, Apr 2026, free/paid tiers; swap write RPC)
# OR bloXroute BDN `polygon_private_tx` (https://api.blxrbdn.com, Authorization header, prepaid balance).
# Public mempool is NOT recommended: a copycat who sees the deploy bytecode can re-send it with higher gas.
set -euo pipefail
cd "$(dirname "$0")"

: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_POLYGON_MAINNET:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_POLYGON_MAINNET=YES" >&2; exit 1; }
READ_RPC="${POLYGON_RPC_URL:-${RPC_URL:-}}"
[ -n "$READ_RPC" ] || { echo "ABORT: set POLYGON_RPC_URL for nonce/gas reads" >&2; exit 1; }
[ "$(cast chain-id --rpc-url "$READ_RPC")" = "137" ] || { echo "ABORT: wrong chain" >&2; exit 1; }

# Build the exact creation bytecode without leaving artifacts in the report folder.
FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex301_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex301_cache}" forge build >/dev/null
BYTECODE=$(FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex301_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex301_cache}" forge inspect TetuAtomicDeployer bytecode)
OWNER=$(cast wallet address --private-key "$PRIVATE_KEY")
BAL=$(cast balance "$OWNER" --rpc-url "$READ_RPC")
python3 -c 'import sys; sys.exit(0 if int(sys.argv[1])>=int(sys.argv[2]) else 1)' "$BAL" 4500000000000000000 || { echo "ABORT: POL gas balance < 4.5 POL" >&2; exit 1; }

GAS_LIMIT="${GAS_LIMIT:-16000000}"
GAS_PRICE_WEI="${GAS_PRICE_WEI:-275000000000}"
PRIORITY_WEI="${PRIORITY_WEI:-25000000000}"

echo "Preparing raw signed contract-creation tx (not printed). owner=$OWNER gas_limit=$GAS_LIMIT"
RAW=$(cast mktx --create "$BYTECODE" \
  --rpc-url "$READ_RPC" --private-key "$PRIVATE_KEY" \
  --gas-limit "$GAS_LIMIT" --gas-price "$GAS_PRICE_WEI" --priority-gas-price "$PRIORITY_WEI" | tr -d '\r\n')
[ -n "$RAW" ] && [ "$RAW" != "null" ] || { echo "ABORT: failed to build raw tx" >&2; exit 1; }

read -r -p "Type PRIVATE-BROADCAST to submit via the configured private path: " ok
[ "$ok" = "PRIVATE-BROADCAST" ] || { echo "aborted"; exit 1; }

if [ -n "${POLYGON_PRIVATE_RPC_URL:-}" ]; then
  echo "Submitting via Polygon Private Mempool RPC endpoint (env POLYGON_PRIVATE_RPC_URL)"
  cast rpc --rpc-url "$POLYGON_PRIVATE_RPC_URL" eth_sendRawTransaction "$RAW"
elif [ -n "${BLXR_AUTH:-}" ]; then
  BLXR_URL="${BLXR_PRIVATE_TX_URL:-https://api.blxrbdn.com/}"
  echo "Submitting via bloXroute BDN polygon_private_tx (env BLXR_AUTH)"
  BODY=$(jq -nc --arg tx "${RAW#0x}" '{jsonrpc:"2.0",id:1,method:"polygon_private_tx",params:{transaction:$tx}}')
  curl -sS -X POST "$BLXR_URL" -H "Authorization: $BLXR_AUTH" -H "Content-Type: application/json" -d "$BODY"
else
  echo "ABORT: no private route configured. Set POLYGON_PRIVATE_RPC_URL (Polygon Private Mempool) or BLXR_AUTH (bloXroute)." >&2
  exit 1
fi
