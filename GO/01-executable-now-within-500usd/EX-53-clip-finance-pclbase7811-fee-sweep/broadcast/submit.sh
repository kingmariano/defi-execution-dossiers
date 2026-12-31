#!/usr/bin/env bash
# EX-53 direct submission wrapper. Delegates to run.sh --broadcast so preflight,
# chain-id/codehash/state checks, and CONFIRM_BROADCAST gate are identical.
# Linea has no Flashbots Protect/MEV Blocker endpoint; the Linea sequencer uses a
# private FCFS mempool. Point RPC_URL/BROADCAST_RPC_URL at your own or a private
# node (Infura/Alchemy/QuickNode/BlockPI) for lower-latency direct-to-sequencer submission.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
