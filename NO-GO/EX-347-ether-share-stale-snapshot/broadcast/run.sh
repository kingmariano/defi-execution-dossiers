#!/usr/bin/env bash
# EX-347 Ether Share stale-snapshot distributor — guarded wrapper.
# Default is read-only DRY-RUN simulation (no tx sent, dummy key 1).
# Broadcast requires BOTH CONFIRM_BROADCAST=YES AND ALLOW_NOGO_EX347=YES plus PRIVATE_KEY env.
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://rpc.mainnet.chain.robinhood.com}"
if [ "${1:-}" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${ALLOW_NOGO_EX347:-}" != "YES" ]; then
    echo "REFUSING: NO-GO package. Broadcast requires CONFIRM_BROADCAST=YES AND ALLOW_NOGO_EX347=YES." >&2
    exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env; never write it to a file}"
  CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
  [ "$CHAIN" = "4663" ] || { echo "ABORT: chain $CHAIN != 4663" >&2; exit 3; }
  echo "BROADCAST MODE (NO-GO acknowledged): deploying PhantomSnapshot + registering CARDIP/GTI/GRINCH on chain 4663"
  exec forge script script/EtherSharePhantom.s.sol:EtherSharePhantom --rpc-url "$RPC_URL" --broadcast -vvvv
fi
echo "DRY-RUN: local simulation only (no key needed, no tx sent)"
exec forge script script/EtherSharePhantom.s.sol:EtherSharePhantom --rpc-url "$RPC_URL" -vvvv
