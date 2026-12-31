#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_ACK_NO_GO_RISK" || "${ALLOW_SELF_FUNDED_LOSS:-}" != "YES_ACK_NEGATIVE_EV" ]]; then
  echo "Refusing broadcast: EX-109 is NO-GO (victim-dependent; self-funded path loses ~2.0773 ETH)." >&2
  echo "Set CONFIRM_BROADCAST=YES_ACK_NO_GO_RISK and ALLOW_SELF_FUNDED_LOSS=YES_ACK_NEGATIVE_EV only for explicit reproduction." >&2
  exit 2
fi
: "${PRIVATE_KEY:?Set PRIVATE_KEY in env}"
: "${RPC_URL:?Set RPC_URL in env}"
exec forge script "$DIR/script/RobinFunExploit.s.sol" --root "$DIR" --rpc-url "$RPC_URL" --broadcast -vvvv "$@"
