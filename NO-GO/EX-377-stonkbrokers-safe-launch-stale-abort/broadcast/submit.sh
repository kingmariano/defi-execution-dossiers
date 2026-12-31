#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL}"
if [ "${1:-}" != "--broadcast" ] || [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${ACK_NO_GO:-}" != "YES" ]; then
  echo "DRY-RUN default: no tx sent. Broadcast requires: CONFIRM_BROADCAST=YES ACK_NO_GO=YES ACTION=... PRIVATE_KEY=\${PRIVATE_KEY} ./submit.sh --broadcast"
  exec ./run.sh
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never print it)}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [ "$CHAIN" != "4663" ]; then echo "ABORT: unsupported chain $CHAIN (need 4663)" >&2; exit 3; fi
PAD="${PAD:-0x8f6782c5Aa37804d08a9b7bf3984Ff3245Fd6cD4}"
ACTION="${ACTION:-preflight}"
TOKEN="${TOKEN:-}"
CODE=$(cast code "$PAD" --rpc-url "$RPC_URL")
BYTES=$(( (${#CODE} - 2) / 2 ))
case "$BYTES" in
  24257|24486|24456) ;;
  *) echo "ABORT: pad code size $BYTES is not an unpatched family" >&2; exit 4;;
esac
if [ "$ACTION" = "sweep_stray" ] || [ "$ACTION" = "squat" ]; then
  if [ -z "$TOKEN" ]; then echo "ABORT: set TOKEN" >&2; exit 5; fi
  IN_USE=$(cast call "$PAD" "launchIdOfToken(address)(uint256)" "$TOKEN" --rpc-url "$RPC_URL" | head -1)
  if [ "${IN_USE:-0}" != "0" ]; then echo "ABORT: token already has active launch id $IN_USE" >&2; exit 6; fi
fi
echo "Preflight OK: chain=$CHAIN pad=$PAD bytes=$BYTES action=$ACTION token=${TOKEN:-none}. NO-GO unless victim armed supply exists."
exec ./run.sh --broadcast
