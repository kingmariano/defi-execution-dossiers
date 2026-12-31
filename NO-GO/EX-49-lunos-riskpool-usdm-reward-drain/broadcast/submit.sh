#!/usr/bin/env bash
# EX-49 direct cast-send alternative (private-mempool route + explicit gates).
# Delegates to run.sh --broadcast so preflight, chain-id, codehash and confirm gates
# are identical. Prefer run.sh for the Foundry script path.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
