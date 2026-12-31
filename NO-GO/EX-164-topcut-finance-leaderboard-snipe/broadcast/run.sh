#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:=https://arb1.arbitrum.io/rpc}"
export RPC_URL
export FOUNDRY_OUT="${TMPDIR:-/tmp}/ex164-broadcast-out"
export FOUNDRY_CACHE_PATH="${TMPDIR:-/tmp}/ex164-broadcast-cache"
cmd="${1:---dry-run}"
case "$cmd" in
  preflight|--dry-run|dry-run|simulate|plan)
    EXECUTE_ONCHAIN=false forge script script/EX164.s.sol:EX164Script --rpc-url "$RPC_URL" -vv
    ;;
  broadcast|execute)
    if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
      echo "ABORT: EX-164 is NO-GO (gate closed until 2026-12-27T04:00:00Z; net at gate ~\$0.18). Set CONFIRM_BROADCAST=YES to proceed." >&2
      exit 1
    fi
    if [[ "${CONFIRM_NO_GO_OVERRIDE:-}" != "YES" ]]; then
      echo "ABORT: EX-164 is a NO-GO package; set CONFIRM_NO_GO_OVERRIDE=YES only after understanding the verdict." >&2
      exit 1
    fi
    if [[ -z "${PRIVATE_KEY:-}" ]]; then
      echo "ABORT: PRIVATE_KEY env is required for broadcast (never stored here)." >&2
      exit 1
    fi
    ./submit.sh
    ;;
  *)
    echo "usage: ./run.sh [--dry-run|preflight|plan|broadcast]" >&2
    exit 1
    ;;
esac
