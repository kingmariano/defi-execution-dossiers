#!/usr/bin/env bash
# Convenience wrapper for EX-134 broadcast. Identical gates to run.sh.
# NO-GO: requires CONFIRM_BROADCAST=YES_I_UNDERSTAND and ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_DUST_ONLY_OR_BOUND_PROVIDER.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
