#!/usr/bin/env bash
# EX-239 broadcast wrapper. Identical gates to run.sh --broadcast.
# VERDICT: NO-GO. Requires CONFIRM_BROADCAST=YES_I_UNDERSTAND and
# ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT plus PRIVATE_KEY + PRIVATE_RPC_URL env.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
