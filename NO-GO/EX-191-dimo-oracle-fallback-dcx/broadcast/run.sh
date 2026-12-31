#!/usr/bin/env bash
# EX-191 DIMO - dry-run/simulation launcher. NEVER broadcasts in default mode.
# Broadcast is intentionally gated behind submit.sh --broadcast AND CONFIRM_BROADCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh --dry-run "$@"
