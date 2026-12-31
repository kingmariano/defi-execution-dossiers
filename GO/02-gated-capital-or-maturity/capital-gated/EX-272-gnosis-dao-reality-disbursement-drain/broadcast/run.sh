#!/usr/bin/env bash
# EX-272 Gnosis DAO RealityModuleERC20 Disbursement drain — guarded runner.
# Default is read-only dry-run (forge test against fork). No key needed for dry-run.
# Broadcast steps require explicit CONFIRM_BROADCAST=YES plus env PRIVATE_KEY and RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
FORK_BLOCK="${FORK_BLOCK:-26740042}"

case "$MODE" in
  --dry-run)
    : "${RPC_URL:?Set RPC_URL to an Ethereum mainnet archive RPC (env only; never commit key-bearing URLs)}"
    forge test --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" -vv
    ;;
  --broadcast-step1|--broadcast-step2|--broadcast-step3)
    : "${RPC_URL:?Set RPC_URL (Ethereum mainnet RPC, env only)}"
    : "${PRIVATE_KEY:?Set PRIVATE_KEY in env (never commit it)}"
    if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
      echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2
    fi
    if [ "$MODE" = "--broadcast-step1" ]; then
      forge script script/ProposeAndAnswer.s.sol:ProposeAndAnswer --rpc-url "$RPC_URL" --broadcast --slow -vvvv
    elif [ "$MODE" = "--broadcast-step2" ]; then
      forge script script/ExecuteProposal.s.sol:ExecuteProposal --rpc-url "$RPC_URL" --broadcast --slow -vvvv
    else
      forge script script/ClaimBond.s.sol:ClaimBond --rpc-url "$RPC_URL" --broadcast --slow -vvvv
    fi
    ;;
  *)
    echo "Usage: $0 [--dry-run | --broadcast-step1 | --broadcast-step2 | --broadcast-step3]" >&2
    exit 2
    ;;
esac
