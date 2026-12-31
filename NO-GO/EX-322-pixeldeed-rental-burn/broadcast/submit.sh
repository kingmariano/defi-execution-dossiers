#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL}"
if [ "${1:-}" != "--broadcast" ] || [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "DRY-RUN default: no tx sent. Broadcast requires: CONFIRM_BROADCAST=YES PRIVATE_KEY=... ./submit.sh --broadcast"
  exec ./run.sh
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never print it)}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [ "$CHAIN" != "4663" ]; then echo "ABORT: unsupported chain $CHAIN (need 4663)" >&2; exit 3; fi
NFT=0x36211456E0bAbB51D4Fb5359d0ad71fC79F9C810
RENTAL=0xF26Be69a711953bD2bee19B95Fd24aEA0C5603f7
TOKEN_ID="${TOKEN_ID:-1}"
ACTION="${ACTION:-list}"
SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
OWNER=$(cast call "$NFT" "ownerOf(uint256)(address)" "$TOKEN_ID" --rpc-url "$RPC_URL" | head -1)
if [ "${OWNER,,}" != "${SENDER,,}" ]; then
  echo "ABORT: sender $SENDER does not own token $TOKEN_ID (owner $OWNER). NO-GO unless you own a token." >&2
  exit 4
fi
if [ "$ACTION" = "burn" ]; then
  RENTER=$(cast call "$RENTAL" "userOf(uint256)(address)" "$TOKEN_ID" --rpc-url "$RPC_URL" | head -1)
  if [ "${RENTER,,}" = "0x0000000000000000000000000000000000000000" ]; then
    echo "ABORT: no active paid rental for token $TOKEN_ID. Victim renter required; cannot manufacture." >&2
    exit 5
  fi
fi
echo "Preflight OK: chain=$CHAIN sender=$SENDER token=$TOKEN_ID action=$ACTION owner=$OWNER. Submitting via forge script --broadcast."
exec ./run.sh --broadcast
