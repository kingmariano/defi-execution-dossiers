#!/usr/bin/env bash
# Explicit TON broadcast wrapper. Delegates all preflight and NO-GO gates to run.sh.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
