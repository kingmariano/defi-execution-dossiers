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

if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: set RPC_URL to an Arbitrum One (chain id 42161) RPC endpoint in the environment." >&2
  exit 1
fi

SENDER_DEFAULT="0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca"

if [[ "$MODE" == "broadcast" ]]; then
  echo 'VERDICT IS NO-GO: actor-gated to depositor 0xFb08... and net ~USD 2.26 (< $5).' >&2
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES in the environment." >&2
    exit 1
  fi
  if [[ "${ALLOW_NOGO_BROADCAST:-}" != "YES" ]]; then
    echo "ABORT: NO-GO package; broadcast also requires ALLOW_NOGO_BROADCAST=YES." >&2
    exit 1
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: broadcast requires PRIVATE_KEY in the environment (must be the registered depositor key)." >&2
    exit 1
  fi
  # Key remains in the environment; it is never echoed or placed on the command line.
  forge script script/RequestRefund.s.sol:RequestRefundScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  # Simulation: explicitly drop PRIVATE_KEY so dry-run never attempts to sign.
  env -u PRIVATE_KEY \
    forge script script/RequestRefund.s.sol:RequestRefundScript \
      --rpc-url "$RPC_URL" \
      --sender "${SENDER:-$SENDER_DEFAULT}" \
      -vvvv
fi
