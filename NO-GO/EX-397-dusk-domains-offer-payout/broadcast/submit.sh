#!/usr/bin/env bash
# Guarded broadcast wrapper. Refuses unless explicit confirmation, public attacker keys and a local signer command are set.
# Keys must live in the signer's own environment; never put keys in this script or in files.
set -euo pipefail
cd "$(dirname "$0")"
: "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=I_UNDERSTAND_ACCEPTANCE_REQUIRES_VICTIM_SIGNATURE}"
: "${DUSK_RECIPIENT_HEX:?Set DUSK_RECIPIENT_HEX (96-byte hex public key)}"
: "${DUSK_BUYER_AUTH_HEX:?Set DUSK_BUYER_AUTH_HEX (32-byte hex authority)}"
: "${DUSK_SIGNER_CMD:?Set DUSK_SIGNER_CMD to your local Dusk wallet/signer command (reads key from its own env)}"
if [ "$CONFIRM_BROADCAST" != "I_UNDERSTAND_ACCEPTANCE_REQUIRES_VICTIM_SIGNATURE" ]; then
  echo "REFUSED: wrong CONFIRM_BROADCAST token" >&2
  exit 3
fi
exec node prepare_offer.mjs --broadcast "$@"
