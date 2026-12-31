#!/usr/bin/env bash
# EX-401 guarded run wrapper — HyperEVM chain id 999. Default is read-only --dry-run.
# Never put keys in files; PRIVATE_KEY and RPC_URL come from env only.
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL_EFF="${RPC_URL:-}"
if [ -z "$RPC_URL_EFF" ]; then echo "ABORT: set RPC_URL to a HyperEVM chain-id-999 RPC" >&2; exit 1; fi
MODE="${1:---dry-run}"
case "$MODE" in
  --dry-run)
    RPC_URL="$RPC_URL_EFF" DIAGNOSTIC=1 SIM_NOW=1803963379 MIN_NET_USD=4.5 python3 preflight.py
    echo "[dry-run] Running fork tests at pin 55255118 (no broadcast)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex-401_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex-401_cache}" \
      forge test --fork-url "$RPC_URL_EFF" --fork-block-number 55255118 --match-path test/FanAppMaturityFork.t.sol -vv
    echo "DRY-RUN COMPLETE. No tx signed or broadcast."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast" >&2; exit 1; }
    [ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-401 is NO-GO duplicate; set CONFIRM_NO_GO_OVERRIDE=YES only if overriding" >&2; exit 1; }
    unset DIAGNOSTIC SIM_NOW ALLOW_EARLY
    RPC_URL="$RPC_URL_EFF" python3 preflight.py
    read -r -p "Type BROADCAST to sign and send EX-401 maturity plan: " ok
    [ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
    RPC_URL="$RPC_URL_EFF" FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex-401_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex-401_cache}" \
      forge script script/FanAppMaturityExploit.s.sol:FanAppMaturityExploitScript --rpc-url "$RPC_URL_EFF" --broadcast -vvvv
    ;;
  *) echo "usage: $0 [--dry-run|--broadcast]" >&2; exit 2;;
esac
