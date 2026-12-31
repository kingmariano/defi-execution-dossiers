#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# NO-GO finding: broadcast is disabled by default and requires explicit acknowledgement.
if [[ "${CONFIRM_BROADCAST:-}" != "YES_ACK_NO_GO_RISK" ]]; then
  echo "Refusing to broadcast: EX-108 is NO-GO (resolved-chest FRgVZW tokens are not permissionlessly obtainable)." >&2
  echo "Export CONFIRM_BROADCAST=YES_ACK_NO_GO_RISK and provide SOLANA_PRIVATE_KEY or SOLANA_KEYPAIR_PATH only if you already control sufficient FRgVZW tokens." >&2
  exit 2
fi
if [[ -z "${SOLANA_PRIVATE_KEY:-}" && -z "${SOLANA_KEYPAIR_PATH:-}" ]]; then
  echo "Set SOLANA_PRIVATE_KEY or SOLANA_KEYPAIR_PATH in the environment (never in a file/command)." >&2
  exit 2
fi
export RPC_URL="${RPC_URL:-https://api.mainnet-beta.solana.com}"
exec python3 "$DIR/exploit_chest.py" --broadcast "$@"
