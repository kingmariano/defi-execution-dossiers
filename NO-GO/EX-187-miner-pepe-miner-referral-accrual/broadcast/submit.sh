#!/usr/bin/env bash
# EX-187 submit wrapper: delegates to run.sh --broadcast (same preflight + NO-GO gates).
# Requires RPC_URL, PRIVATE_KEY, PHASE=buy|refSell|sell, REF_ADDRESS/REF_PRIVATE_KEY as needed,
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX187, ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
