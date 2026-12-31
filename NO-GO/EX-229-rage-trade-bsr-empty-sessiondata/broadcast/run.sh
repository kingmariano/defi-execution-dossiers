#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
ACTION="${ACTION:-}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --action) ACTION="${2:?}"; shift ;;
    --test) MODE="dry-run" ;;
    *) echo "unknown arg $1" >&2; exit 2 ;;
  esac
  shift
done

if [[ "$MODE" == "dry-run" ]]; then
  echo "[EX-229] DRY-RUN: fork proofs at fresh pins (no signing, no broadcast)"
  forge test -vv
  exit 0
fi

if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX229" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX229" >&2
  exit 1
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "Missing env PRIVATE_KEY" >&2; exit 1; }
[[ -n "$ACTION" ]] || { echo "Missing ACTION (--action op_old_larry|op_old_larry_all|op_rage|arb_rage_ep|unwind_larry)" >&2; exit 1; }

CHAIN="op"
case "$ACTION" in
  arb_rage_ep) CHAIN="arb" ;;
  op_old_larry|op_old_larry_all|op_rage|unwind_larry) CHAIN="op" ;;
  control_patched) echo "control_patched is a read-only negative control; run forge test instead"; exit 2 ;;
  *) echo "unknown ACTION $ACTION" >&2; exit 2 ;;
esac
if [[ "$CHAIN" == "op" ]]; then
  RPC="${OP_PRIVATE_RPC_URL:-${OP_RPC:-}}"
  [[ -n "$RPC" ]] || { echo "Set OP_RPC or OP_PRIVATE_RPC_URL" >&2; exit 1; }
else
  RPC="${ARB_PRIVATE_RPC_URL:-${ARB_RPC:-}}"
  [[ -n "$RPC" ]] || { echo "Set ARB_RPC or ARB_PRIVATE_RPC_URL" >&2; exit 1; }
fi
echo "[EX-229] Broadcasting ACTION=$ACTION on $CHAIN (key read from env; never printed)"
for i in 1 2 3; do
  ACTION="$ACTION" forge script script/RageActions.s.sol:RageActions --rpc-url "$RPC" --broadcast -vv
  # For multi-victim action, one script call broadcasts all 5 ops; loop is for manual retry if RPC drops.
  break
done
