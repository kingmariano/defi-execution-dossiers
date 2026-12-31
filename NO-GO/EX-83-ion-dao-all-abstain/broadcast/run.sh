#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# EX-83 ION DAO (Osmosis osmosis-1) — guarded tx runner. NO-GO package.
# Install deps outside the repo:
#   npm install --prefix /tmp/ex83-tx @cosmjs/cosmwasm-stargate@0.39.0 @cosmjs/stargate@0.39.0 @cosmjs/proto-signing@0.39.0 @cosmjs/encoding@0.39.0
: "${OSMOSIS_RPC_URL:=https://osmosis-rpc.publicnode.com}"
: "${OSMOSIS_LCD_URL:=https://osmosis-rest.publicnode.com}"
: "${NODE_PATH:=/tmp/ex83-tx/node_modules}"
export OSMOSIS_RPC_URL OSMOSIS_LCD_URL NODE_PATH

if [[ ! -d "$NODE_PATH/@cosmjs" ]]; then
  echo "ABORT: CosmJS not found at NODE_PATH=$NODE_PATH. Install with:" >&2
  echo "  npm install --prefix /tmp/ex83-tx @cosmjs/cosmwasm-stargate@0.39.0 @cosmjs/stargate@0.39.0 @cosmjs/proto-signing@0.39.0 @cosmjs/encoding@0.39.0" >&2
  exit 1
fi

cmd="${1:---dry-run}"
case "$cmd" in
  preflight|plan|--dry-run|dryrun|simulate|stake|propose|vote|execute|claim_deposit|unstake|claim)
    node tx.cjs "$@"
    ;;
  broadcast)
    step="${2:-}"
    if [[ ! "$step" =~ ^(stake|propose|vote|execute|claim_deposit|unstake|claim)$ ]]; then
      echo "ABORT: usage: ./run.sh broadcast {stake|propose|vote|execute|claim_deposit|unstake|claim}" >&2
      exit 1
    fi
    if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
      echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast (EX-83 is NO-GO: token acquisition impossible; 7-day vote lock; exit cap ~\$669)" >&2
      exit 1
    fi
    if [[ "${CONFIRM_NO_GO_OVERRIDE:-}" != "YES" ]]; then
      echo "ABORT: EX-83 is a NO-GO package; set CONFIRM_NO_GO_OVERRIDE=YES only after verified OTC acquisition of >=738.614282 ION" >&2
      exit 1
    fi
    if [[ -z "${OSMOSIS_MNEMONIC:-}" ]]; then
      echo "ABORT: OSMOSIS_MNEMONIC env is required for signing (never stored here)" >&2
      exit 1
    fi
    if [[ "$step" =~ ^(vote|execute|claim_deposit)$ && -z "${PROPOSAL_ID:-}" ]]; then
      echo "ABORT: PROPOSAL_ID env required for broadcast $step" >&2
      exit 1
    fi
    node tx.cjs --broadcast "$step"
    ;;
  *)
    echo "ABORT: unknown command $cmd" >&2
    exit 1
    ;;
esac
