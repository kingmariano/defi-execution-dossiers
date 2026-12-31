#!/usr/bin/env bash
# EX-119 broadcast-only wrapper. Requires explicit confirmation env vars and a key from env.
# NEVER run this unless you have accepted the NO-GO verdict and set a private/trusted RPC in RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX119" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX119" >&2; exit 1
fi
if [ "${EX119_UNDERSTAND_NO_GO:-}" != "YES" ]; then
  echo "ABORT: EX-119 net USD is ~\$0.28 (< \$5). Set EX119_UNDERSTAND_NO_GO=YES to acknowledge." >&2; exit 1
fi
: "${RPC_URL:?ABORT: export RPC_URL (Polygon PoS RPC; private/protected endpoint if available)}"
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally (never store in a file)}"
exec ./run.sh --broadcast
