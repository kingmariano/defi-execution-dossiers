#!/usr/bin/env bash
# EX-139 direct submission wrapper. Delegates to run.sh --broadcast with all
# preflight, chain-id/codehash/state checks and CONFIRM_BROADCAST gate.
# Base has no public p2p mempool (centralized sequencer; no Flashbots Protect/MEV Blocker
# on Base). For private submission use the Blink/Merkle Base gateway
# https://base.merkle.io or your own/private Base RPC as BROADCAST_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
