#!/usr/bin/env bash
# EX-336 broadcast wrapper. Identical gates to run.sh --broadcast.
# VERDICT: NO-GO. Requires CONFIRM_BROADCAST=YES_I_UNDERSTAND and
# ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_03_USD plus PRIVATE_KEY + PRIVATE_RPC_URL env.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
