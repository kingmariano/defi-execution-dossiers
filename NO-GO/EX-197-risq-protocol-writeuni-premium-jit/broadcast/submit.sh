#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Wrapper: requires explicit confirmation and env vars; never embeds keys.
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "Use: CONFIRM_BROADCAST=YES PRIVATE_KEY=... RPC_URL=... ACTION=enter ./submit.sh --broadcast" >&2
  exit 2
fi
exec ./run.sh --broadcast
