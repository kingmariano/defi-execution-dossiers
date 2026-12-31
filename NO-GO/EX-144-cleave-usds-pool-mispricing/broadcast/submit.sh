#!/usr/bin/env bash
# EX-144 guarded broadcast wrapper. Requires explicit confirmation; never echoes keys.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSED: set CONFIRM_BROADCAST=YES to broadcast (default is dry-run)." >&2
  exit 1
fi
if [ "${ACK_BELOW_5USD:-NO}" != "yes" ]; then
  echo "REFUSED: this package is NO-GO (net ~\$0.15 << \$5). Set ACK_BELOW_5USD=yes to override." >&2
  exit 1
fi
: "${RPC_URL:?set RPC_URL (env only)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY (env only; never written to disk)}"

ACTION="${ACTION:-split}"
case "$ACTION" in
  split)  CONTRACT=SplitBuy ;;
  settle) CONTRACT=SettleRedeem ;;
  exit)   CONTRACT=ExitSwap ;;
  *) echo "Unknown ACTION=$ACTION (use split|settle|exit)" >&2; exit 2 ;;
esac

# The Foundry script reads PRIVATE_KEY from env via vm.envUint inside Solidity.
# Never pass the key on the command line.
echo "BROADCASTING ACTION=$ACTION contract=$CONTRACT chain=1 (private RPC recommended)"
forge script "script/CleaveExec.s.sol:$CONTRACT" --rpc-url "$RPC_URL" --broadcast -vvvv
