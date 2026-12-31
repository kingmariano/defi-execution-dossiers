#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL}"
if [ "${1:-}" != "--broadcast" ] || [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${ACK_DUST_ONLY:-}" != "YES" ]; then
  echo "DRY-RUN default: no tx sent. Broadcast requires: CONFIRM_BROADCAST=YES ACK_DUST_ONLY=YES PRIVATE_KEY=\${PRIVATE_KEY} ./submit.sh --broadcast"
  exec ./run.sh
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never print it)}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [ "$CHAIN" != "8453" ]; then echo "ABORT: unsupported chain $CHAIN (need 8453)" >&2; exit 3; fi
HUB=0x8aCe76Ce99032d3F74a12b1258aa645D889fBD0D
KASD2=0x73a373609e0E74cF01CbA0071e89dF86C3254f28
CODEHASH=$(cast keccak "$(cast code "$HUB" --rpc-url "$RPC_URL")")
if [ "${CODEHASH,,}" != "0x4cc633878e0d5b5eb4b2f5f9468a5d34cb7c9a41ec8a965c1da1ce686d480da3" ]; then
  echo "ABORT: hub codehash changed ($CODEHASH)" >&2; exit 4
fi
LBC_ETH=$(cast call "$HUB" "lbcs(address)(uint256,address,string,string,uint256,uint256,uint256,bool,bool,bool,address)" "$KASD2" --rpc-url "$RPC_URL" | sed -n '5p')
if [ "$LBC_ETH" = "0" ]; then echo "ABORT: kasd2 ethBalance is zero (already drained)" >&2; exit 5; fi
echo "Preflight OK: chain=$CHAIN hub=$HUB kasd2_ethBalance=$LBC_ETH. NO-GO dust path: broadcasting only because both confirmations were supplied."
exec ./run.sh --broadcast
