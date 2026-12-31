#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "REFUSING TO BROADCAST: set CONFIRM_BROADCAST=YES explicitly." >&2
    exit 2
  fi
  if [[ -z "${STARKNET_PRIVATE_KEY:-}" ]]; then echo "REFUSING: STARKNET_PRIVATE_KEY env missing." >&2; exit 2; fi
  if [[ -z "${ATTACKER_ADDRESS:-}" ]]; then echo "REFUSING: ATTACKER_ADDRESS env missing." >&2; exit 2; fi
  if [[ -z "${STARKNET_RPC:-${RPC_URL:-}}" ]]; then echo "REFUSING: STARKNET_RPC/RPC_URL env missing." >&2; exit 2; fi
  echo "BROADCASTING atomic xfam exploit from $ATTACKER_ADDRESS (key not printed)"
  python3 xfam_exploit.py --broadcast --address "$ATTACKER_ADDRESS"
else
  echo "DRY-RUN (read-only simulation; no broadcast, no key needed)"
  python3 xfam_exploit.py --dry-run
fi
