#!/usr/bin/env bash
# EX-51 private/trusted submission wrapper — HyperEVM (chain id 999).
# VERDICT: NO-GO. HyperEVM has no public P2P mempool / Flashbots Protect; transactions
# are forwarded to Hyperliquid validators/sequencer in plaintext. Use your own or a
# trusted dedicated HyperEVM RPC via PRIVATE_RPC_URL (defaults to RPC_URL).
# Never put keys in files; PRIVATE_KEY and RPC URLs come from env.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to a HyperEVM RPC for preflight (no key in file)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-51 is NO-GO; set CONFIRM_NO_GO_OVERRIDE=YES only after accepting sub-$5 economics" >&2; exit 1; }

PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-$RPC_URL}"
KEYS=0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44
KEYS_HASH=0xfc5cbb91f4ea6230f6701e67725990200adb54657c708ce5241a8b488c6d9a54
CREATOR="${CREATOR:-0x3905F9b4022fD9cF379807645b5A3487b4F96566}"
DUPLICATE_COUNT="${DUPLICATE_COUNT:-100}"
MIN_PROFIT_WEI="${MIN_PROFIT_WEI:-0}"

CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN" = "999" ] || { echo "ABORT: wrong chain id $CHAIN" >&2; exit 1; }
HASH=$(cast keccak "$(cast code "$KEYS" --rpc-url "$RPC_URL")")
[ "$HASH" = "$KEYS_HASH" ] || { echo "ABORT: Keys codehash changed: $HASH" >&2; exit 1; }
OWNER=$(cast call "$KEYS" "owner()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
[ "$OWNER" = "0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e" ] || { echo "ABORT: owner changed" >&2; exit 1; }
echo "Preflight OK: HyperEVM chain_id=999, Keys codehash/owner OK"
echo "No private mempool exists on HyperEVM: submit through own/trusted RPC $PRIVATE_RPC_URL; atomic executor prevents sequencer interleaving."
echo "CREATOR=$CREATOR DUPLICATE_COUNT=$DUPLICATE_COUNT MIN_PROFIT_WEI=$MIN_PROFIT_WEI"

read -r -p "Type PRIVATE-BROADCAST to send via $PRIVATE_RPC_URL: " ok
[ "$ok" = "PRIVATE-BROADCAST" ] || { echo "aborted"; exit 1; }
CREATOR="$CREATOR" DUPLICATE_COUNT="$DUPLICATE_COUNT" MIN_PROFIT_WEI="$MIN_PROFIT_WEI" \
  forge script script/FanFunExploit.s.sol:FanFunExploitScript \
  --rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation -vvvv
