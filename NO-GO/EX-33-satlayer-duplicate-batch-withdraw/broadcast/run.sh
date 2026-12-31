#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# EX-33 SatLayer / Cube LST Staking Hub — Babylon Genesis (bbn-1) guarded tx runner.
# NO-GO package: read/preflight/dry-run by default; broadcast requires explicit gate + env mnemonic.
# Install deps outside the repo: npm install --prefix /tmp/satlayer-tx @cosmjs/cosmwasm@0.39.0 @cosmjs/proto-signing@0.39.0 @cosmjs/stargate@0.39.0 @cosmjs/encoding@0.39.0
: "${BBN_RPC_URL:=https://babylon-rpc.polkachu.com}"
: "${BBN_LCD_URL:=https://babylon-api.polkachu.com}"
: "${NODE_PATH:=/tmp/satlayer-tx/node_modules}"
export BBN_RPC_URL BBN_LCD_URL NODE_PATH

if [[ ! -d "$NODE_PATH/@cosmjs" ]]; then
  echo "ABORT: CosmJS not found at NODE_PATH=$NODE_PATH. Install with:" >&2
  echo "  npm install --prefix /tmp/satlayer-tx @cosmjs/cosmwasm@0.39.0 @cosmjs/proto-signing@0.39.0 @cosmjs/stargate@0.39.0 @cosmjs/encoding@0.39.0" >&2
  exit 1
fi

cmd="${1:-preflight}"
case "$cmd" in
  preflight|plan|--dry-run)
    node tx.cjs "$cmd"
    ;;
  stake|unstake|withdraw)
    # default dry-run; no broadcast unless --broadcast branch below
    node tx.cjs "$cmd"
    ;;
  broadcast)
    step="${2:-}"
    if [[ ! "$step" =~ ^(stake|unstake|withdraw)$ ]]; then
      echo "ABORT: usage: ./run.sh broadcast {stake|unstake|withdraw}" >&2
      exit 1
    fi
    if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
      echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast (EX-33 is NO-GO: dust + 51h lock)" >&2
      exit 1
    fi
    if [[ -z "${BBN_MNEMONIC:-}" ]]; then
      echo "ABORT: BBN_MNEMONIC env is required for signing" >&2
      exit 1
    fi
    node tx.cjs preflight >/dev/null
    if [[ "$step" == "withdraw" && -z "${BATCH_ID:-}" ]]; then
      echo "ABORT: BATCH_ID env required for withdraw" >&2
      exit 1
    fi
    node tx.cjs --broadcast "$step"
    ;;
  *)
    echo "ABORT: unknown command $cmd" >&2
    exit 1
    ;;
esac
