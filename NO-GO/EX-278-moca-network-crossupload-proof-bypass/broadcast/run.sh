#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL (Moca Chain RPC, e.g. https://rpc.mocachain.org or https://moca.drpc.org)}"
if [ "$MODE" = "--broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES (and PRIVATE_KEY in env)"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env for broadcast}"
  forge script src/CrossUpload.s.sol:CrossUpload --rpc-url "$RPC_URL" --broadcast -vvvv
else
  # Simulation only: never pass --broadcast. PRIVATE_KEY optional; if unset a dummy simulation key is used.
  forge script src/CrossUpload.s.sol:CrossUpload --rpc-url "$RPC_URL" -vvvv
fi
