#!/usr/bin/env bash
# EX-401 private/trusted submission wrapper — HyperEVM chain id 999.
# HyperEVM has NO public mempool/private relay; use your own or trusted dedicated RPC.
# Keys/RPC URLs from env only; no keys in files.
set -euo pipefail
cd "$(dirname "$0")"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
: "${RPC_URL:?set RPC_URL to a HyperEVM chain-id-999 RPC}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast" >&2; exit 1; }
[ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-401 is NO-GO duplicate; set CONFIRM_NO_GO_OVERRIDE=YES only if overriding" >&2; exit 1; }
PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-$RPC_URL}"
unset DIAGNOSTIC SIM_NOW ALLOW_EARLY
RPC_URL="$RPC_URL" python3 preflight.py
read -r -p "Type PRIVATE-BROADCAST to send EX-401 maturity plan via trusted RPC: " ok
[ "$ok" = "PRIVATE-BROADCAST" ] || { echo "aborted"; exit 1; }
FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex-401_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex-401_cache}" \
  forge script script/FanAppMaturityExploit.s.sol:FanAppMaturityExploitScript --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
