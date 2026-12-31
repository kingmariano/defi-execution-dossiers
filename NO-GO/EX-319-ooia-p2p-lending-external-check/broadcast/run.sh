#!/usr/bin/env bash
# EX-319 OOIA P2P lending — guarded TON runner.
# VERDICT: NO-GO (on-chain net +0.066382364 TON = ~$0.045; < $5; ETH-treasury net ~-$0.62).
# Default mode --dry-run: preflight reads + unsigned message build only; no key/no send.
# Broadcast requires explicit env consent AND TON_MNEMONIC from env (never printed).
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

if [[ "$MODE" == "--dry-run" ]]; then
  export DRY_RUN=1
else
  if [[ -n "${PRIVATE_KEY:-}${MNEMONIC:-}" ]]; then
    echo "ABORT: do not use PRIVATE_KEY/MNEMONIC; set TON_MNEMONIC only (env)" >&2
    exit 1
  fi
  : "${TON_MNEMONIC:?set TON_MNEMONIC (24-word TON wallet mnemonic) in env for --broadcast}"
  if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX319" ]]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX319" >&2
    exit 1
  fi
  if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_EX319_DUST" ]]; then
    echo "ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX319_DUST only if you accept dust profit (~$0.045)." >&2
    exit 1
  fi
  export DRY_RUN=0
fi

export TONCENTER_RPC_URL="${TONCENTER_RPC_URL:-https://toncenter.com/api/v2/jsonRPC}"
export MASTER_ADDRESS="${MASTER_ADDRESS:-EQAboKdDr5w2vB-Z2FoRPeunrvycBdwVOK9V4Wy6re07hF1m}"
export MAX_OFFER_TON="${MAX_OFFER_TON:-10}"

if [[ ! -d node_modules ]]; then
  echo "Note: node_modules missing; run 'npm install' in this directory first (not committed)." >&2
fi
if [[ ! -d node_modules ]]; then
  echo "ABORT: cannot run node_attack without npm install (@ton/ton, @ton/core, @ton/crypto)." >&2
  exit 1
fi

node ton_attack.mjs
if [[ "$MODE" == "--dry-run" ]]; then
  echo "DRY-RUN complete: preflight only, no message broadcast/signed."
else
  echo "BROADCAST complete: verify NFT ownership and balance delta above. Expected net +66,382,364 lamports; below $5 NO-GO."
fi
