#!/usr/bin/env bash
# EX-330 b402 Solana — guarded wrapper. Default is read-only --dry-run.
set -euo pipefail
cd "$(dirname "$0")"

mode="${1:---dry-run}"
case "$mode" in
  --dry-run|preflight|--plan)
    exec python3 b402_execute.py "$mode"
    ;;
  --broadcast)
    if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
      echo "ABORT: set CONFIRM_BROADCAST=YES only after reading REPORT.md and confirming live state" >&2
      exit 2
    fi
    if [[ "${CONFIRM_RISK_ACK:-}" != "YES" ]]; then
      echo "ABORT: set CONFIRM_RISK_ACK=YES (multi-tx proof generation, live victim may withdraw, private submission required)" >&2
      exit 2
    fi
    exec python3 b402_execute.py --broadcast
    ;;
  *)
    echo "usage: ./run.sh [--dry-run|--plan|--broadcast]" >&2
    exit 2
    ;;
esac
