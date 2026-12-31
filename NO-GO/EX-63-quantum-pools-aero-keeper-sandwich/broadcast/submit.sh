#!/usr/bin/env bash
# EX-63 wrapper: delegates to run.sh --broadcast so all preflight, chain-id,
# codehash, eligibility and double-confirmation gates are identical. NOT RECOMMENDED.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
