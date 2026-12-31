#!/usr/bin/env bash
# EX-64 wrapper: delegates to run.sh --broadcast so all preflight, chain-id,
# codehash, pending/cooldown and double-confirmation gates are identical.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
