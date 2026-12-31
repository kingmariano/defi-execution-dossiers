#!/usr/bin/env bash
# EX-191 DIMO TwapV3 fallback exploit - guarded launcher.
# Default = DRY-RUN (local fork at pinned block 99624301, no key needed, no broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_KEY env AND RPC_URL env.
# Because the exploit is multi-block (125 tick-moving swaps + final flashloan tx), live mode only deploys and
# funds DimoAttackHelper; then follow broadcast/README.md to call rotateStep 0..124 across blocks and finalize().
# NOTE: verdict is NO-GO: DCX is non-transferable and has no on-chain cash exit.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (Polygon archive/RPC; never store key-bearing URL in files)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
[[ "$CHAIN_ID" == "137" ]] || { echo "ABORT: RPC_URL chain id '$CHAIN_ID' != 137 (Polygon)" >&2; exit 2; }

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
  echo "ABORT: EX-191 verdict is NO-GO (DCX non-transferable/no exit). Broadcasting would burn ~\$219 with \$0 realizable value. Set NO_GO_ACK=YES to run the auditable deploy anyway." >&2
  [[ "${NO_GO_ACK:-}" == "YES" ]] || exit 3
  echo "LIVE DEPLOY MODE: deploying DimoAttackHelper and funding 2000 POL via RPC_URL; keys read from env only."
  forge script BroadcastDimo.s.sol --tc BroadcastDimo --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: local fork at block 99624301; no transaction broadcast, no key used."
  forge script BroadcastDimo.s.sol --tc BroadcastDimo --rpc-url "$RPC_URL" -vvvv
fi
