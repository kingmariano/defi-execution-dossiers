#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Guarded broadcast entry point. Dry-run is the default in run.sh.
if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "Refusing to broadcast: export CONFIRM_BROADCAST=YES after reading README.md and preflight." >&2
  exit 1
fi
: "${RPC_URL:?Set RPC_URL}"
: "${PRIVATE_KEY:?Set PRIVATE_KEY in environment only}"

echo "Preflight reminder: Gensyn has no Flashbots/MEV-Blocker relay; submit via a dedicated RPC."
echo "ACTION=${ACTION:-buy}. This will call forge script --broadcast against chain id 685689."
exec ./run.sh
