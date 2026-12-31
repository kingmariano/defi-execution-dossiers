#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL (Base mainnet RPC, e.g. https://mainnet.base.org)}"
: "${ATTESTATION_JSON:?set ATTESTATION_JSON to a Primus attestation JSON file (see attestation.template.json)}"
TMPENV="$(mktemp)"
trap 'rm -f "$TMPENV"' EXIT
python3 attestation_to_env.py "$ATTESTATION_JSON" > "$TMPENV"
set -a
. "$TMPENV"
set +a
if [ "$MODE" = "--broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env for broadcast}"
  forge script src/Claim.s.sol:Claim --rpc-url "$RPC_URL" --broadcast -vvvv
else
  forge script src/Claim.s.sol:Claim --rpc-url "$RPC_URL" -vvvv
fi
