#!/usr/bin/env bash
# Guarded broadcast wrapper. Refuses unless explicit confirmation and key env are set.
# Never put keys in this script or shell history; export them in your own environment.
set -euo pipefail
cd "$(dirname "$0")"
: "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_STATE_TAKEOVER_NO_PROFIT to broadcast}"
: "${SOLANA_PRIVATE_KEY:?Set SOLANA_PRIVATE_KEY in the environment (base58 64-byte secret key)}"
if [ "$CONFIRM_BROADCAST" != "I_UNDERSTAND_BROADCAST_STATE_TAKEOVER_NO_PROFIT" ]; then
  echo "REFUSED: wrong CONFIRM_BROADCAST token" >&2
  exit 3
fi
exec python3 dsx_takeover.py --broadcast "$@"
