#!/usr/bin/env bash
# EX-272 private-mempool submission wrapper (Ethereum mainnet).
# Default private RPC is Flashbots Protect (REDACTED); override PRIVATE_RPC_URL.
# Requires env: PRIVATE_KEY, CONFIRM_BROADCAST=YES, PRIVATE_RPC_URL (or defaults Flashbots).
# Never pass keys on the command line or commit them.
set -euo pipefail
cd "$(dirname "$0")"

STEP="${1:?Usage: ./submit.sh <step1|step2|step3>}"
PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-REDACTED}"
: "${PRIVATE_KEY:?Set PRIVATE_KEY in env}"
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "ABORT: submit.sh requires CONFIRM_BROADCAST=YES" >&2; exit 2
fi

case "$STEP" in
  step1)
    forge script script/ProposeAndAnswer.s.sol:ProposeAndAnswer --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
    ;;
  step2)
    forge script script/ExecuteProposal.s.sol:ExecuteProposal --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
    ;;
  step3)
    forge script script/ClaimBond.s.sol:ClaimBond --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
    ;;
  *)
    echo "Usage: $0 <step1|step2|step3>" >&2; exit 2
    ;;
esac
