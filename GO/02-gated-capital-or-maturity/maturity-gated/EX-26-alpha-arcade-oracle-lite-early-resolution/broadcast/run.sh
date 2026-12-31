#!/usr/bin/env bash
# Guarded launcher for EX-26 Alpha Arcade Oracle-Lite early-resolution package.
# Dry-run is the default. Broadcast requires explicit --broadcast AND CONFIRM_BROADCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"

PHASE="${1:-preflight}"
shift || true
# default phase handling: optional second arg phase name or flags
if [[ "$PHASE" == "prepare" || "$PHASE" == "finalize" || "$PHASE" == "preflight" || "$PHASE" == "merge" ]]; then :; else
  echo "usage: $0 [preflight|prepare|finalize|merge] [--dry-run] [--broadcast] [extra exploit.py flags]" >&2
  exit 2
fi

BROADCAST=0
EXTRA=()
for arg in "$@"; do
  if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; EXTRA+=("$arg");
  elif [[ "$arg" == "--dry-run" ]]; then EXTRA+=("$arg");
  else EXTRA+=("$arg"); fi
done

python3 -c "import algosdk" 2>/dev/null || { echo "ABORT: Python package 'algosdk' is required (pip install algosdk)" >&2; exit 2; }

if [[ "$BROADCAST" == "1" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "ABORT: --broadcast refused; export CONFIRM_BROADCAST=YES only after reviewing --dry-run output" >&2; exit 2
  fi
  if [[ -z "${ALGORAND_MNEMONIC:-}" ]]; then
    echo "ABORT: --broadcast requires ALGORAND_MNEMONIC in environment (never put it in files or shell history)" >&2; exit 2
  fi
else
  if [[ "${CONFIRM_BROADCAST:-}" == "YES" ]]; then
    echo "NOTE: CONFIRM_BROADCAST=YES is set but --broadcast was not passed; running DRY-RUN only." >&2
  fi
fi

exec python3 exploit.py --phase "$PHASE" "${EXTRA[@]}"
