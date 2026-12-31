#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
case "$MODE" in
  --dry-run)
    exec python3 tronsave_drain.py --dry-run
    ;;
  --broadcast)
    exec python3 tronsave_drain.py --broadcast
    ;;
  *)
    echo "Usage: ./run.sh [--dry-run|--broadcast]" >&2
    echo "Default is --dry-run. Broadcast also requires env confirmations; see README.md." >&2
    exit 2
    ;;
esac
