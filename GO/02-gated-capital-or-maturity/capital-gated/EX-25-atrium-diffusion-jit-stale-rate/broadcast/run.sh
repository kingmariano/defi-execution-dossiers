#!/usr/bin/env bash
# Guarded launcher for EX-25 Atrium Diffusion stale-rate JIT package (Cardano mainnet).
# Dry-run is the default. Broadcast requires explicit --broadcast AND CONFIRM_BROADCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"

ACTION="${1:-preflight}"
shift || true
if [[ "$ACTION" != "preflight" && "$ACTION" != "deposit" && "$ACTION" != "withdraw" ]]; then
  echo "usage: $0 [preflight|deposit|withdraw] [--dry-run] [--broadcast] [extra atrium_jit.py flags]" >&2
  exit 2
fi

BROADCAST=0
EXTRA=()
for arg in "$@"; do
  if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; EXTRA+=("$arg");
  elif [[ "$arg" == "--dry-run" ]]; then EXTRA+=("$arg");
  else EXTRA+=("$arg"); fi
done

if [[ -z "${CARDANO_ADDRESS:-}" ]]; then
  echo "ABORT: set CARDANO_ADDRESS to your Shelley mainnet address (bech32)." >&2; exit 2
fi

if [[ "$BROADCAST" == "1" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "ABORT: --broadcast refused; export CONFIRM_BROADCAST=YES only after reviewing --dry-run output" >&2; exit 2
  fi
  if [[ -z "${CARDANO_SIGNING_KEY_FILE:-}" || ! -f "${CARDANO_SIGNING_KEY_FILE:-}" ]]; then
    echo "ABORT: --broadcast requires CARDANO_SIGNING_KEY_FILE pointing to a local .skey file (never stored in repo)" >&2; exit 2
  fi
  if [[ -z "${CARDANO_NODE_SOCKET_PATH:-}" ]]; then
    echo "ABORT: --broadcast requires CARDANO_NODE_SOCKET_PATH for cardano-cli query tip --mainnet / submission" >&2; exit 2
  fi
  if ! command -v "${CARDANO_CLI_BIN:-cardano-cli}" >/dev/null 2>&1; then
    echo "ABORT: cardano-cli not found (install cardano-cli/cardano-node v10+ or set CARDANO_CLI_BIN)" >&2; exit 2
  fi
else
  if [[ "${CONFIRM_BROADCAST:-}" == "YES" ]]; then
    echo "NOTE: CONFIRM_BROADCAST=YES is set but --broadcast was not passed; running DRY-RUN only." >&2
  fi
fi

exec python3 atrium_jit.py --action "$ACTION" "${EXTRA[@]}"
