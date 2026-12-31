#!/usr/bin/env bash
# EX-152 guarded submission wrapper — PulseChain (chain id 369), NO-GO package.
# PulseChain has no verified Flashbots/MEV Blocker-style private relay; submit via a trusted
# direct RPC/validator endpoint in RPC_URL. Never put keys in files; PRIVATE_KEY and RPC_URL come from env.
# Default mode is refusal; requires explicit confirmations.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to a PulseChain RPC for preflight (no key in file)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-152 is NO-GO; set CONFIRM_NO_GO_OVERRIDE=YES only after accepting tiny/negative economics" >&2; exit 1; }

CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN" = "369" ] || { echo "ABORT: wrong chain id $CHAIN (expected 369)" >&2; exit 1; }

echo "Preflight OK: PulseChain chain_id=369"
echo 'Private-mempool note: no documented Flashbots Protect/MEV Blocker/bloXroute/Merkle/Titan relay on chain 369; use a trusted direct RPC/validator endpoint. Copying risk is tiny but non-zero; profit is capped <$0.017.'
echo "WPLS_IN=${WPLS_IN:-2933642} wei (optimal on-chain dust stake; see evidence/fork_test.log)"
read -r -p "Type PRIVATE-BROADCAST to run guarded two-phase broadcast via $RPC_URL: " ok
[ "$ok" = "PRIVATE-BROADCAST" ] || { echo "aborted"; exit 1; }
./run.sh --broadcast
