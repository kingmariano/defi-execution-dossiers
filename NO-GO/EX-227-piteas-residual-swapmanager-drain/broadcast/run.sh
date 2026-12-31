#!/usr/bin/env bash
# EX-227 Piteas residual sweep - guarded launcher. Default = DRY-RUN simulation (no tx sent).
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; fi
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: set RPC_URL (PulseChain RPC, env only)" >&2; exit 2; }
CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN" == "369" ]] || { echo "ABORT: chain id $CHAIN != 369" >&2; exit 2; }
SM=0x58aB37D02696A481E2e5b5779967F3F4d237baA9
PAXG=0x38a3D6C44CFc5FB66cCe59185ef3399f1D750A4c
echo "Preflight: chain=369 router=0x6BF228eb7F8ad948d37deD07E595EfddfaAF88A6 swapManager=$SM"
echo "Preflight: SwapManager.PAXG_raw=$(cast call "$PAXG" 'balanceOf(address)(uint256)' "$SM" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "Preflight: gas_price_wei=$(cast gas-price --rpc-url "$RPC_URL")"
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX227_NO_GO" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX227_NO_GO" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required (never commit/echo)" >&2; exit 2; }
  echo "BROADCAST MODE: sweeping residual and exiting to USDC (NO-GO; max ~2.70 USDC gross)."
  forge script script/PiteasResidualSweep.s.sol:PiteasResidualSweep --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating on fork; no transaction broadcast."
  forge script script/PiteasResidualSweep.s.sol:PiteasResidualSweep --rpc-url "$RPC_URL" --skip-simulation -vvvv
fi
