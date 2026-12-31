#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:-preflight}"
: "${RPC_URL:?export RPC_URL=<Cronos RPC URL; never commit key-bearing URLs>}"
case "$MODE" in
  preflight|dry-run)
    echo "[dry-run] Running read-only live-state preflight (no signing, no broadcast)."
    echo "[dry-run] Expected at pinned state: ABORT because round 15 validated==lastSeq (no pending authenticated prefix)."
    if forge script script/Preflight.s.sol:Preflight --rpc-url "$RPC_URL" -vv; then
      echo "[dry-run] Preflight conditions met; simulate Execute.s.sol against a fork before any broadcast."
    else
      echo "[dry-run] Preflight aborted (expected at current state). No transaction signed or sent."
      exit 2
    fi
    ;;
  deploy)
    if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
      echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES and export PRIVATE_KEY + RPC_URL." >&2; exit 1
    fi
    : "${PRIVATE_KEY:?export PRIVATE_KEY only in your shell; never paste it into files or chat}"
    echo "[broadcast] Deploying InoAttack (CONFIRM_BROADCAST=YES). Key read inside Foundry from env, never printed."
    forge script script/Deploy.s.sol:Deploy --rpc-url "$RPC_URL" --broadcast -vv
    ;;
  execute)
    if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
      echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES (and PRIVATE_KEY, RPC_URL, ATTACK_CONTRACT, ROUND, THROUGH, FRONT_IN, TOKEN_OUT)." >&2; exit 1
    fi
    : "${PRIVATE_KEY:?export PRIVATE_KEY only in your shell}" "${ATTACK_CONTRACT:?}" "${TOKEN_OUT:?}"
    export ROUND="${ROUND:-15}"
    export FRONT_IN="${FRONT_IN:-20000000}"
    : "${THROUGH:?export THROUGH=<pending validated through sequence>}"
    echo "[broadcast] Submitting atomic attack tx (CONFIRM_BROADCAST=YES). No private mempool exists on Cronos; direct RPC submission."
    forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" --broadcast -vv
    ;;
  *)
    echo "Usage: N=... $0 [preflight|deploy|execute]" >&2; exit 2;;
esac
