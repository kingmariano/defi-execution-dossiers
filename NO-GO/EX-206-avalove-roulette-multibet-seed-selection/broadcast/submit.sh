#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
ACTION="${ACTION:-}"
if [ "${CONFIRM_BROADCAST:-}" != "EX-206-ATTACK" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=EX-206-ATTACK to broadcast. EX-206 is a NO-GO (max lucky net < \$1)." >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: export PRIVATE_KEY in the environment (never put it in a file)." >&2
  exit 2
fi
case "$ACTION" in
  deploy|commit|reveal|sweep) ;;
  *) echo "REFUSING: set ACTION=deploy|commit|reveal|sweep" >&2; exit 2 ;;
esac
if [ "$ACTION" != "deploy" ] && [ -z "${ATTACKER:-}" ]; then
  echo "REFUSING: set ATTACKER=0x... (deployed AvaloveAttacker) for ACTION=$ACTION" >&2; exit 2
fi
RPC_URL="${RPC_URL:-https://api.avax.network/ext/bc/C/rpc}"
export RPC_URL
export PRIVATE_KEY
export ACTION
[ -n "${ATTACKER:-}" ] && export ATTACKER
echo "[EX-206] Read-only preflight..."
forge script script/Preflight.s.sol:Preflight --rpc-url "$RPC_URL" -vv
echo "[EX-206] Broadcasting ACTION=$ACTION with env key..."
exec forge script script/Attack.s.sol:Attack --rpc-url "$RPC_URL" --broadcast -vvvv
