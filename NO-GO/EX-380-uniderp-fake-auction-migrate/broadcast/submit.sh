#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${UNICHAIN_RPC:?Set UNICHAIN_RPC (env only)}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "Refusing: set CONFIRM_BROADCAST=YES explicitly to broadcast." >&2
  exit 1
fi
if [[ "${ALLOW_NEGATIVE_EV:-}" != "YES" ]]; then
  echo "Refusing: EX-380 is NO-GO / negative EV (~-$1.10 at current state). Set ALLOW_NEGATIVE_EV=YES only if you intentionally want to reproduce a loss." >&2
  exit 1
fi
: "${PRIVATE_KEY:?Set PRIVATE_KEY in env (never written to files)}"
: "${RECEIVER:?Set RECEIVER to your receiving address}"
forge script script/EX380.s.sol:EX380 --rpc-url "$UNICHAIN_RPC" --broadcast -vvvv
