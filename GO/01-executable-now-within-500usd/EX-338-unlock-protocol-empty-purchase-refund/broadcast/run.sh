#!/usr/bin/env bash
# DRY-RUN / SIMULATION ONLY. Never pass --broadcast here.
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://rpc.gnosischain.com}"
PIN_BLOCK="${PIN_BLOCK:-50048239}"
FORGE_BIN="${FORGE_BIN:-forge}"

if [ -z "${PRIVATE_KEY:-}" ]; then
  # Ephemeral key for local simulation only; the script never broadcasts in this mode.
  PRIVATE_KEY="$(cast wallet new --json | jq -r '.data[0].private_key')"
  export PRIVATE_KEY
  echo "[run.sh] PRIVATE_KEY unset: generated an ephemeral simulation key (not persisted)."
fi

echo "[run.sh] Simulating on Gnosis (chainId 100) fork at block ${PIN_BLOCK} via RPC_URL env/default"
"$FORGE_BIN" script src/DrainScript.s.sol:DrainScript \
  --rpc-url "$RPC_URL" \
  --fork-block-number "$PIN_BLOCK" \
  -vvvv
echo "[run.sh] Simulation complete. No transaction was broadcast."
