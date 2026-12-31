#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
STAGE="all"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --stage) STAGE="${2:?}"; shift ;;
    --claim) MODE="claim" ;;
    *) echo "unknown arg $1"; exit 2 ;;
  esac
  shift
done

if [[ "$MODE" == "dry-run" ]]; then
  echo "[EX-228] DRY-RUN fork proofs (no signing, no broadcast)"
  forge test -vv
  exit 0
fi

if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX228" ]]; then
  echo "Refusing broadcast: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX228" >&2
  exit 1
fi

require_env() { [[ -n "${!1:-}" ]] || { echo "Missing env $1" >&2; exit 1; }; }

if [[ "$MODE" == "claim" ]]; then
  require_env PRIVATE_KEY
  require_env ETH_RPC
  if [[ -n "${ARB_EXPLOIT_TX:-}" && -n "${ARB_COMMIT_TX:-}" ]]; then
    python3 claim.py claim --chain arb --token USDT --exploit-tx "$ARB_EXPLOIT_TX" --commit-tx "$ARB_COMMIT_TX" --send --wait "${CLAIM_WAIT:-0}"
  fi
  if [[ -n "${POLY_USDT_EXPLOIT_TX:-}" && -n "${POLY_USDT_COMMIT_TX:-}" ]]; then
    python3 claim.py claim --chain polygon --token USDT --exploit-tx "$POLY_USDT_EXPLOIT_TX" --commit-tx "$POLY_USDT_COMMIT_TX" --send --wait "${CLAIM_WAIT:-0}"
  fi
  if [[ -n "${POLY_USDC_EXPLOIT_TX:-}" && -n "${POLY_USDC_COMMIT_TX:-}" ]]; then
    python3 claim.py claim --chain polygon --token USDC --exploit-tx "$POLY_USDC_EXPLOIT_TX" --commit-tx "$POLY_USDC_COMMIT_TX" --send --wait "${CLAIM_WAIT:-0}"
  fi
  exit 0
fi

require_env PRIVATE_KEY

if [[ "$STAGE" == "all" || "$STAGE" == "source" ]]; then
  require_env ARB_RPC
  require_env POLY_RPC
  echo "[EX-228] source exploit Arbitrum USDT (private mempool recommended)"
  ACTION=exploit_arb forge script script/PlexusActions.s.sol:PlexusActions --rpc-url "${ARB_PRIVATE_RPC_URL:-$ARB_RPC}" --broadcast -vv
  echo "[EX-228] source exploit Polygon USDT"
  ACTION=exploit_poly_usdt forge script script/PlexusActions.s.sol:PlexusActions --rpc-url "${POLY_PRIVATE_RPC_URL:-$POLY_RPC}" --broadcast -vv
  echo "[EX-228] source exploit Polygon USDC.e"
  ACTION=exploit_poly_usdc forge script script/PlexusActions.s.sol:PlexusActions --rpc-url "${POLY_PRIVATE_RPC_URL:-$POLY_RPC}" --broadcast -vv
fi

if [[ "$STAGE" == "all" || "$STAGE" == "commit" ]]; then
  require_env ARB_RPC
  require_env POLY_RPC
  echo "[EX-228] commit Arbitrum pending transfer (single-leaf root)"
  ACTION=commit_arb forge script script/PlexusActions.s.sol:PlexusActions --rpc-url "${ARB_PRIVATE_RPC_URL:-$ARB_RPC}" --broadcast -vv
  echo "[EX-228] commit Polygon USDT pending transfer"
  ACTION=commit_poly_usdt forge script script/PlexusActions.s.sol:PlexusActions --rpc-url "${POLY_PRIVATE_RPC_URL:-$POLY_RPC}" --broadcast -vv
  echo "[EX-228] commit Polygon USDC.e pending transfer"
  ACTION=commit_poly_usdc forge script script/PlexusActions.s.sol:PlexusActions --rpc-url "${POLY_PRIVATE_RPC_URL:-$POLY_RPC}" --broadcast -vv
fi
