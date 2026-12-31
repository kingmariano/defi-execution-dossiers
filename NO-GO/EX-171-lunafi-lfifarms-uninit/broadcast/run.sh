#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then
  MODE="broadcast"
  shift
elif [[ "${1:-}" == "--dry-run" ]]; then
  shift
fi
PHASE="${1:-phase1}"

if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: set RPC_URL to a Polygon (chain id 137) RPC endpoint in the environment." >&2
  exit 1
fi

run_phase1() {
  if [[ "$MODE" == "broadcast" ]]; then
    forge script script/DeployExploiter.s.sol:DeployExploiterScript --rpc-url "$RPC_URL" --gas-price "${GAS_PRICE_WEI:-300000000000}" --broadcast -vvvv
  else
    env -u PRIVATE_KEY forge script script/DeployExploiter.s.sol:DeployExploiterScript \
      --rpc-url "$RPC_URL" --sender "${SENDER:-0x000000000000000000000000000000000000c0DE}" -vvvv
  fi
}

run_phase2() {
  if [[ -z "${EXPLOITER:-}" ]]; then
    echo "ABORT: phase2 requires EXPLOITER=<deployed LunaFiExploiter address>." >&2
    exit 1
  fi
  if [[ "$MODE" == "broadcast" ]]; then
    forge script script/HarvestAndSell.s.sol:HarvestAndSellScript --rpc-url "$RPC_URL" --gas-price "${GAS_PRICE_WEI:-300000000000}" --broadcast -vvvv
  else
    env -u PRIVATE_KEY forge script script/HarvestAndSell.s.sol:HarvestAndSellScript \
      --rpc-url "$RPC_URL" --sender "${SENDER:-0x000000000000000000000000000000000000c0DE}" -vvvv
  fi
}

if [[ "$MODE" == "broadcast" ]]; then
  echo 'VERDICT IS NO-GO: net ~USD 4.25 (< $5 floor; gross ceiling USD 4.35).' >&2
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" || "${ALLOW_NOGO_BROADCAST:-}" != "YES" ]]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES and ALLOW_NOGO_BROADCAST=YES to broadcast." >&2
    exit 1
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: set PRIVATE_KEY in the environment." >&2
    exit 1
  fi
  if [[ "$PHASE" == "all" ]]; then
    echo "ABORT: broadcast phase1 first, wait >=1 block, set EXPLOITER, then run --broadcast phase2." >&2
    exit 1
  fi
fi

case "$PHASE" in
  phase1) run_phase1 ;;
  phase2) run_phase2 ;;
  all)
    run_phase1
    if [[ -n "${EXPLOITER:-}" ]]; then run_phase2; else
      echo "Phase1 simulation done. For live run, broadcast phase1, wait >=1 block, set EXPLOITER and run phase2."
    fi
    ;;
  *) echo "Usage: $0 [--dry-run|--broadcast] {phase1|phase2|all}" >&2; exit 2 ;;
esac
