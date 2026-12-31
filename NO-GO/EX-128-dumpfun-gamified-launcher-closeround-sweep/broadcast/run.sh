#!/usr/bin/env bash
set -euo pipefail
# EX-128 Solana guarded runner. Default = dry-run preflight; never broadcasts by default.
cd "$(dirname "$0")"
MODE="--dry-run"
for arg in "$@"; do
  case "$arg" in
    --broadcast) MODE="--broadcast" ;;
    --dry-run|--simulate) MODE="$arg" ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done
if [ "$MODE" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "REFUSING: --broadcast requires CONFIRM_BROADCAST=YES" >&2
    exit 2
  fi
  if [ -z "${SOLANA_PRIVATE_KEY:-}" ]; then
    echo "REFUSING: --broadcast requires SOLANA_PRIVATE_KEY in env" >&2
    exit 2
  fi
  if [ -z "${SOLANA_RPC_URL:-}" ]; then
    echo "REFUSING: --broadcast requires SOLANA_RPC_URL in env (private/paid RPC; no key URLs in files)" >&2
    exit 2
  fi
fi
exec python3 crank.py "$MODE"
