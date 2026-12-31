#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:?Set RPC_URL (Elysium 99901 RPC)}"
export RPC_URL
CONFIRM="YES_I_UNDERSTAND_EX355_BROADCAST"
SCRIPT="script/Capture.s.sol:CaptureScript"
echo "== EX-355 Boxa V2 zero-holder reward capture (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "99901" ]]; then echo "ABORT: chain id $CHAIN_ID != 99901"; exit 1; fi
if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required for broadcast"; exit 2; fi
  echo "WARNING: broadcasting EX-355 3-tx exploit; expected on-chain net ~0.00364 HYPE = $0.24 < $5 and Elysium exit blocked."
  forge script "$SCRIPT" --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default): preflight reads only; no transaction sent."
  forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
fi
