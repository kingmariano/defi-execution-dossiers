#!/usr/bin/env bash
# Guarded runner for EX-46 (Token Mill Solana V1 first-staker pending staking fee capture).
# Default is read-only DRY-RUN simulation. Set CONFIRM_BROADCAST=YES and provide a key env
# only if you deliberately intend to sign and broadcast. Never commit secrets.
set -euo pipefail
cd "$(dirname "$0")"

: "${SOLANA_RPC_URL:?Set SOLANA_RPC_URL to a Solana mainnet-beta RPC endpoint. Do not embed keys in files.}"

# 1) Cluster/genesis check (Solana mainnet-beta)
GENESIS="$(python3 - <<'PY'
import json, os, urllib.request
url = os.environ["SOLANA_RPC_URL"]
req = urllib.request.Request(
    url,
    data=json.dumps({"jsonrpc":"2.0","id":1,"method":"getGenesisHash","params":[]}).encode(),
    headers={"Content-Type":"application/json","User-Agent":"Mozilla/5.0"},
)
print(json.load(urllib.request.urlopen(req, timeout=30))["result"])
PY
)"
MAINNET_GENESIS=5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d
if [ "$GENESIS" != "$MAINNET_GENESIS" ]; then
  echo "ABORT: RPC genesis hash $GENESIS is not Solana mainnet-beta ($MAINNET_GENESIS)." >&2
  exit 1
fi

MARKET="${MARKET:-9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM}"
WRAP="${WRAP_LAMPORTS:-1000000}"
MIN_NET="${MIN_NET_LAMPORTS:-1000}"
PRIORITY_FEE="${PRIORITY_FEE_MICROLAMPORTS:-0}"
COMPUTE_LIMIT="${COMPUTE_UNIT_LIMIT:-400000}"

PY_ARGS=(--market "$MARKET" --wrap-lamports "$WRAP" --min-net-lamports "$MIN_NET"
         --priority-fee-micro-lamports "$PRIORITY_FEE" --compute-unit-limit "$COMPUTE_LIMIT")

if [ "${CONFIRM_BROADCAST:-NO}" = "YES" ]; then
  if [ -z "${SOLANA_KEYPAIR_PATH:-}" ] && [ -z "${SOLANA_PRIVATE_KEY:-}" ]; then
    echo "ABORT: CONFIRM_BROADCAST=YES requires SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY in env." >&2
    exit 1
  fi
  echo "CONFIRM_BROADCAST=YES detected: will sign and broadcast one capture transaction for market $MARKET." >&2
  python3 token_mill_execute.py --broadcast "${PY_ARGS[@]}"
else
  if [ -z "${SOLANA_KEYPAIR_PATH:-}" ] && [ -z "${SOLANA_PRIVATE_KEY:-}" ] && [ -z "${SOLANA_USER_PUBKEY:-}" ]; then
    echo "ABORT: dry-run needs SOLANA_USER_PUBKEY (read-only) or a signing key env." >&2
    exit 1
  fi
  echo "Dry-run mode (read-only simulateTransaction; no transaction sent). Set CONFIRM_BROADCAST=YES + key to broadcast." >&2
  python3 token_mill_execute.py --dry-run "${PY_ARGS[@]}"
fi
