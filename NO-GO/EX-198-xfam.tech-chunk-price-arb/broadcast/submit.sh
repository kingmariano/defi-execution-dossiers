#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "Use: CONFIRM_BROADCAST=YES STARKNET_PRIVATE_KEY=... ATTACKER_ADDRESS=0x... STARKNET_RPC=... ./submit.sh --broadcast" >&2
  exit 2
fi
exec ./run.sh --broadcast
