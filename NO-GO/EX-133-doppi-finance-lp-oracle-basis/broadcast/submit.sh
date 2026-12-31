#!/usr/bin/env bash
# Convenience wrapper for EX-133 broadcast. Identical gates to run.sh.
# NO-GO: requires CONFIRM_BROADCAST=YES_I_UNDERSTAND and ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_MAX_BASIS_0_08_USD.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
