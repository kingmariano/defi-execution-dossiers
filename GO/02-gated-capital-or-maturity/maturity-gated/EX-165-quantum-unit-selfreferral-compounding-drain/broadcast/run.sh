#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:=https://bsc-rpc.publicnode.com}"
export RPC_URL
export FOUNDRY_OUT="${TMPDIR:-/tmp}/ex165-broadcast-out"
export FOUNDRY_CACHE_PATH="${TMPDIR:-/tmp}/ex165-broadcast-cache"
cmd="${1:---dry-run}"
case "$cmd" in
  preflight|--dry-run|dry-run|simulate|plan)
    EXECUTE_ONCHAIN=false forge script script/EX165.s.sol:EX165Script --rpc-url "$RPC_URL" -vv
    ;;
  invest)
    STEP=invest ./submit.sh invest
    ;;
  withdraw)
    if [[ "${CONFIRM_MATURITY:-}" != "YES" ]]; then
      echo "ABORT: set CONFIRM_MATURITY=YES only after block.timestamp >= projected maturity (2027-06-29T05:32:19Z from fresh pin) and script precondition passes." >&2
      exit 1
    fi
    STEP=withdraw ./submit.sh withdraw
    ;;
  broadcast)
    step="${2:-}"
    if [[ "$step" != "invest" && "$step" != "withdraw" ]]; then
      echo "ABORT: usage: ./run.sh broadcast {invest|withdraw}" >&2
      exit 1
    fi
    if [[ "$step" == "withdraw" && "${CONFIRM_MATURITY:-}" != "YES" ]]; then
      echo "ABORT: set CONFIRM_MATURITY=YES for withdraw after maturity." >&2
      exit 1
    fi
    STEP="$step" ./submit.sh "$step"
    ;;
  *)
    echo "usage: ./run.sh [--dry-run|preflight|plan|invest|withdraw|broadcast {invest|withdraw}]" >&2
    exit 1
    ;;
esac
