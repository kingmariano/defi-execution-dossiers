#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL (Ethereum mainnet RPC)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (fresh helper EOA key; never commit)}"
: "${INVESTOR_PRIVATE_KEY:?export INVESTOR_PRIVATE_KEY (historical investor key; never commit)}"
: "${CONFIRM_BROADCAST:?set CONFIRM_BROADCAST=YES only after review}"
[ "$CONFIRM_BROADCAST" = "YES" ] || { echo "ABORT: CONFIRM_BROADCAST must equal YES" >&2; exit 1; }
[ "${CONFIRM_INVESTOR_ROLE:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_INVESTOR_ROLE=YES (requires controlling existing whitelisted investor)" >&2; exit 1; }
[ "${ACKNOWLEDGE_NEGATIVE_NET:-NO}" = "YES" ] || { echo "ABORT: set ACKNOWLEDGE_NEGATIVE_NET=YES (gross ~\$0.007 vs gas ~\$0.19)" >&2; exit 1; }
echo "WARNING: EX-342 is NO-GO: requires existing investor key and nets ~-\$0.18; broadcasting only if you explicitly accepted."
./run.sh --preflight-only
PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-$RPC_URL}"
EXEC_MODE=broadcast CONFIRM_BROADCAST=YES CONFIRM_INVESTOR_ROLE=YES ACKNOWLEDGE_NEGATIVE_NET=YES \
  forge script script/FiasVestDrain.s.sol:FiasVestDrainScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vv
