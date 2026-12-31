#!/usr/bin/env bash
# EX-96 Pumper Launchpad self-transfer inflation - guarded launcher.
# VERDICT IS NO-GO: gross live custody is $4.3829, outbound LayerZero quote is
# 1.5942 USDT0, so net is < $5. Do NOT broadcast on mainnet.
# Default mode: dry-run simulation (no transactions sent).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
SCRIPT_KIND="pool"
for arg in "$@"; do
  case "$arg" in
    --broadcast) MODE="broadcast" ;;
    --dry-run) MODE="dry-run" ;;
    --reward) SCRIPT_KIND="reward" ;;
    --pool) SCRIPT_KIND="pool" ;;
    *) echo "unknown arg: $arg" >&2; exit 2 ;;
  esac
done

if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2
fi
if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: RPC_URL env var required (Stable mainnet JSON-RPC, chain id 988)" >&2; exit 2
fi

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "988" ]]; then
  echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 988 (Stable)" >&2; exit 2
fi

if [[ "$SCRIPT_KIND" == "reward" ]]; then
  SCRIPT="script/PumperRewardDrain.s.sol"
  export REWARD_TARGET_LIMIT="${REWARD_TARGET_LIMIT:-1}"
else
  SCRIPT="script/PumperDrain.s.sol"
  export TARGET_LIMIT="${TARGET_LIMIT:-2}"
fi
export BUY_VALUE_WEI="${BUY_VALUE_WEI:-10000000000000}"
export INFLATE_ROUNDS="${INFLATE_ROUNDS:-34}"

# Preflight: show chain/block/summary without printing keys.
echo "Preflight: chain=$CHAIN_ID block=$(cast block-number --rpc-url "$RPC_URL") script=$SCRIPT mode=$MODE"
echo "NO-GO notice: total live legacy custody is ~4.38 WgUSDT ($4.38), below the $5 GO floor before 1.59 USDT0 bridge fee."

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (dedicated/own node or private route; no public Flashbots relay exists on Stable)" >&2; exit 2; }
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "988" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 988" >&2; exit 2; }
  # Do not run SIMULATE_FUND in real broadcast.
  unset SIMULATE_FUND || true
  echo "LIVE BROADCAST MODE: sending via PRIVATE_RPC_URL (unsupported NO-GO path)."
  forge script "$SCRIPT" --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  # Fork-only simulation: fund the placeholder/preflight EOA in the local fork
  # so gas/value validation passes even without a funded key. This never
  # affects chain state and is skipped in broadcast mode.
  export SIMULATE_FUND="${SIMULATE_FUND:-1}"
  echo "DRY-RUN MODE: local fork simulation only; no transaction will be broadcast."
  forge script "$SCRIPT" --rpc-url "$RPC_URL" --skip-simulation -vv
fi
