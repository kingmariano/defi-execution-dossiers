#!/usr/bin/env bash
# EX-226 PerpieWallet re-init drain - guarded launcher. Default = DRY-RUN simulation (no tx sent).
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; fi
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: set RPC_URL (Arbitrum One RPC, env only)" >&2; exit 2; }
CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN" == "42161" ]] || { echo "ABORT: chain id $CHAIN != 42161" >&2; exit 2; }
WALLET=0x4D2D89B3Cd32CA55E133e739b7435886afDc2e93
echo "Preflight: chain=42161 wallet=$WALLET"
echo "Preflight: wallet.code_size=$(cast code "$WALLET" --rpc-url "$RPC_URL" | awk '{print (length($0)-2)/2}')"
echo "Preflight: wallet.owner=$(cast call "$WALLET" 'owner()(address)' --rpc-url "$RPC_URL")"
echo "Preflight: wallet.nonce=$(cast call "$WALLET" 'nonce()(uint256)' --rpc-url "$RPC_URL")"
echo "Preflight: wallet.balance_wei=$(cast balance "$WALLET" --rpc-url "$RPC_URL")"
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX226_NO_GO" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX226_NO_GO" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required (never commit/echo)" >&2; exit 2; }
  echo "BROADCAST MODE: sending atomic takeover+drain (NO-GO; residual dust only)."
  forge script script/PerpieAtomicDrain.s.sol:PerpieAtomicDrain --rpc-url "$RPC_URL" --broadcast --skip-simulation -vvvv
else
  echo "DRY-RUN MODE: simulating on fork; no transaction broadcast."
  forge script script/PerpieAtomicDrain.s.sol:PerpieAtomicDrain --rpc-url "$RPC_URL" --skip-simulation -vvvv
fi
