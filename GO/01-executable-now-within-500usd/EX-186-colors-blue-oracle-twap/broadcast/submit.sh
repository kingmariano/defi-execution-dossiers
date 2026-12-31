#!/usr/bin/env bash
# EX-186 submit wrapper: delegates to run.sh --broadcast so all preflight,
# codehash, chain-id, env-key and double-confirmation gates are identical.
# Requires: RPC_URL, PRIVATE_KEY, SWAPPER_ADDRESS,
#           CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX186, ACKNOWLEDGE_BOUNDARY_RISK=YES_EX186
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
