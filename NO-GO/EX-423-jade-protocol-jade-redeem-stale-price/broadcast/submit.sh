#!/usr/bin/env bash
# EX-423 guarded broadcast wrapper. NO-GO economically (hard cap < $0.032);
# broadcast refuses unless explicitly confirmed. Uses run.sh (same checks).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after reading NO-GO economics in REPORT.md" >&2; exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "REFUSING: PRIVATE_KEY env required" >&2; exit 2; fi
exec "$SCRIPT_DIR/run.sh" --broadcast
