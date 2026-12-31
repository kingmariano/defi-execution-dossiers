#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Default: READ-ONLY simulation (no --broadcast). Requires PRIVATE_KEY and RPC_URL in env.
: "${PRIVATE_KEY:?Set PRIVATE_KEY in env (never in a file/command)}"
: "${RPC_URL:?Set RPC_URL in env (never commit key-bearing RPC URLs)}"
echo "EX-109 is NO-GO: this script reproduces the self-funded path, with expected net ~-2.0773 ETH."
if [[ "${CONFIRM_BROADCAST:-}" == "YES_ACK_NO_GO_RISK" && "${ALLOW_SELF_FUNDED_LOSS:-}" == "YES_ACK_NEGATIVE_EV" ]]; then
  echo "Explicit confirmation present: executing forge script WITH --broadcast (will send transactions)."
  exec forge script "$DIR/script/RobinFunExploit.s.sol" --root "$DIR" --rpc-url "$RPC_URL" --broadcast -vvvv "$@"
fi
exec forge script "$DIR/script/RobinFunExploit.s.sol" --root "$DIR" --rpc-url "$RPC_URL" -vvvv "$@"
