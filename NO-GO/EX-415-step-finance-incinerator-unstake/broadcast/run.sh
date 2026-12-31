#!/usr/bin/env bash
# EX-415 Step Finance incinerator-unstake — guarded runner.
# Default is READ-ONLY dry-run simulation. Broadcast requires --broadcast,
# CONFIRM_BROADCAST=YES and a Solana key env (never printed/stored).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
OUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --out) shift; OUT="$1" ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "REFUSING: broadcast requires CONFIRM_BROADCAST=YES" >&2
    exit 2
  fi
  if [ -z "${SOLANA_KEYPAIR_PATH:-}" ] && [ -z "${SOLANA_PRIVATE_KEY:-}" ]; then
    echo "REFUSING: broadcast requires SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY in env" >&2
    exit 2
  fi
  if [ -n "$OUT" ]; then
    exec python3 execute.py --broadcast --out "$OUT"
  else
    exec python3 execute.py --broadcast
  fi
else
  if [ -n "$OUT" ]; then
    exec python3 execute.py --dry-run --out "$OUT"
  else
    exec python3 execute.py --dry-run
  fi
fi
