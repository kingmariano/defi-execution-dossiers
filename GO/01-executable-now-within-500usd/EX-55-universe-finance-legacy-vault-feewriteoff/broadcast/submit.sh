#!/usr/bin/env bash
# EX-55 submit wrapper: delegates to run.sh --broadcast so preflight, chain-id,
# codehash, state, balance, and double-confirmation gates are identical.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
