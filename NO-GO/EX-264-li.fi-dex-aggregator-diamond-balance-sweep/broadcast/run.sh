#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHAIN="${CHAIN:-nibiru}"

if [[ "$CHAIN" == "nibiru" ]]; then
  : "${RPC_URL:?set RPC_URL to a Nibiru RPC endpoint}"
  SCRIPT="src/SweepNibiru.s.sol:SweepNibiru"
  TARGET="$RPC_URL"
elif [[ "$CHAIN" == "erc20" ]]; then
  : "${RPC_URL:?set RPC_URL to the target chain RPC endpoint}"
  : "${TARGET_DIAMOND:?set TARGET_DIAMOND}"
  : "${TARGET_TOKEN:?set TARGET_TOKEN}"
  : "${TARGET_FEE_FORWARDER:?set TARGET_FEE_FORWARDER}"
  : "${TARGET_TAG:?set TARGET_TAG}"
  SCRIPT="src/SweepERC20.s.sol:SweepERC20"
  TARGET="$RPC_URL"
else
  echo "unknown CHAIN=$CHAIN (expected nibiru|erc20)" >&2
  exit 2
fi

cd "$ROOT"
if [[ "${CONFIRM_BROADCAST:-}" == "YES" ]]; then
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env before real broadcast}"
  echo "CONFIRM_BROADCAST=YES; broadcasting $SCRIPT to $CHAIN (keys read from env; never printed)"
  forge script "$SCRIPT" --rpc-url "$TARGET" --broadcast -vvvv
else
  echo "DRY-RUN (default): simulating $SCRIPT against $CHAIN; no transaction will be broadcast"
  forge script "$SCRIPT" --rpc-url "$TARGET" -vvvv
fi
