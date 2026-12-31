#!/usr/bin/env bash
# Explicit guarded broadcast wrapper for EX-256.
# Requires BOTH EXPLICIT_BROADCAST=YES and CONFIRM_EX_256=YES plus SUI_PRIVATE_KEY in env.
# Never pass keys as CLI arguments or store them in files.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "${EXPLICIT_BROADCAST:-}" != "YES" ] || [ "${CONFIRM_EX_256:-}" != "YES" ]; then
  echo "Refusing to broadcast: set EXPLICIT_BROADCAST=YES and CONFIRM_EX_256=YES" >&2
  exit 2
fi
if [ -z "${SUI_PRIVATE_KEY:-}" ]; then
  echo "Refusing to broadcast: SUI_PRIVATE_KEY is not set in the environment" >&2
  exit 2
fi
exec "$DIR/run.sh" "$@"
