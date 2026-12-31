#!/usr/bin/env bash
# EX-172 Miner ERCX xMINER batch-wrap drain (Ethereum chainId 1).
# VERDICT: NO-GO — realizable USD is $0 (no DEX/bridge exit for MINER).
# Default mode: read-only local fork simulation (NO broadcast, NO key).
# Broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX-172, EX172_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO,
#   DRY_RUN=false and PRIVATE_KEY from env. Never store keys or key-bearing RPC URLs in files.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
PIN_BLOCK="${PIN_BLOCK:-26702457}"
case "${1:-}" in
  ""|--dry-run) MODE="dry-run" ;;
  --broadcast) MODE="broadcast" ;;
  *) echo "usage: $0 [--dry-run|--broadcast]" >&2; exit 2 ;;
esac

if [ "$MODE" = "dry-run" ]; then
  FORK_RPC_URL="${FORK_RPC_URL:-${RPC_URL:-https://ethereum-rpc.publicnode.com}}"
  CHAIN_ID="$(cast chain-id --rpc-url "$FORK_RPC_URL" 2>/dev/null || true)"
  [ "$CHAIN_ID" = "1" ] || { echo "ABORT: fork RPC chain id '$CHAIN_ID' != 1" >&2; exit 1; }
  echo "=== EX-172 DRY RUN (simulation only, no tx signed/broadcast) pin=$PIN_BLOCK ==="
  DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript \
    --fork-url "$FORK_RPC_URL" --fork-block-number "$PIN_BLOCK" -vv
  echo "=== EX-172 DRY RUN COMPLETE: no transaction signed or broadcast ==="
else
  : "${RPC_URL:?ABORT: export RPC_URL (Ethereum mainnet private RPC, e.g. Flashbots Protect REDACTED)}"
  [ "${CONFIRM_BROADCAST:-}" = "YES_BROADCAST_EX-172" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX-172" >&2; exit 1; }
  [ "${EX172_ACK_NO_GO:-}" = "YES_I_UNDERSTAND_NO_GO" ] || { echo "ABORT: EX-172 is NO-GO (no MINER exit liquidity). Set EX172_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO to proceed anyway." >&2; exit 1; }
  : "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY from env (never stored in files)}"
  CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
  [ "$CHAIN_ID" = "1" ] || { echo "ABORT: RPC chain id '$CHAIN_ID' != 1" >&2; exit 1; }
  echo "=== EX-172 BROADCAST (NO-GO acknowledged; use private RPC only) ==="
  DRY_RUN=false forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast -vv
fi
