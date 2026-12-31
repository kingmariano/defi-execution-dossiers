#!/usr/bin/env bash
set -euo pipefail
# Default: DRY-RUN simulation only (no --broadcast, no signing, no funds move).
# Private RPC required for actual broadcast: Avalanche C-Chain has no canonical
# Flashbots-style private mempool; use your own/private RPC or direct node when
# submitting the single atomic creation transaction.
DIR="$(cd "$(dirname "$0")" && pwd)"
CMD=(forge script "$DIR/script/Exploit.s.sol:Exploit" --rpc-url "${AVAX_RPC:?set AVAX_RPC}" --evm-version paris -vvvv)
for arg in "$@"; do
  if [[ "$arg" == "--broadcast" ]]; then
    echo "ABORT: run.sh never broadcasts. Use submit.sh with CONFIRM_BROADCAST=YES and PRIVATE_RPC_URL." >&2
    exit 1
  fi
done
cd "$DIR"
exec "${CMD[@]}" "$@"
