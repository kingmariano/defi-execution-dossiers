#!/usr/bin/env bash
set -euo pipefail
# Default: dry-run (no signing, no submission). Requires ATTACKER_ADDRESS or MNEMONIC env.
# Broadcast: pass --broadcast with CONFIRM_BROADCAST=YES and MNEMONIC env (keys never printed).
DIR="$(cd "$(dirname "$0")" && pwd)"
MODE="${1:-}"
if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2
    exit 1
  fi
  shift || true
  exec python3 "$DIR/mayz_protocol_update_min_ada.py" --broadcast "$@"
else
  exec python3 "$DIR/mayz_protocol_update_min_ada.py" "$@"
fi
