#!/usr/bin/env bash
# Guarded launcher for EX-149 (Robots.Farm FreeOpen cross-batch sweep, Robinhood Chain id 4663).
# Default --dry-run runs a local fork simulation only (PRIVATE_KEY unset/ignored).
# Verdict NO-GO: no pending victim batch at pin and conditional best-case net < $5.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
if [[ $# -gt 0 ]]; then
  case "$1" in
    --dry-run|--broadcast) MODE="$1"; shift ;;
    *) echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2 ;;
  esac
fi

FREE="0x76F6DAb224225Ab5F9c7a5C5F14BC34af08aDd29"
FARM="0x8F0A83Ef95c253FcEd8fEdC440e70fF378155830"
ITEMS="0xb9754377F3F07d2750F41B4f5A72792d0F1D24f0"
OIL="0xa3647aa0d193306b96286270f8675398a4bfef6d"
EXPECTED_FREE_HASH="0xfd291db82ef08a30b4c337b1fbcfc8591ed40ff1d73d2b566b7c9c5ac235cb68"
EXPECTED_FARM_HASH="0xa11452c9a448ca2049d4f200592fa968c129f8baae9c46c6582d398690bd5d5f"
: "${RPC_URL:?set RPC_URL to a Robinhood Chain (chain id 4663) RPC endpoint; never embed key-bearing URLs in files}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "4663" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 4663 (Robinhood Chain)." >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")
fh=$(cast keccak "$(cast code "$FREE" --rpc-url "$RPC_URL")")
mh=$(cast keccak "$(cast code "$FARM" --rpc-url "$RPC_URL")")
if [[ "$fh" != "$EXPECTED_FREE_HASH" || "$mh" != "$EXPECTED_FARM_HASH" ]]; then
  echo "ABORT: codehash mismatch FreeOpen=$fh Farm=$mh." >&2
  exit 1
fi
paused=$(cast call "$FREE" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
pending=$(cast call "$FARM" "pendingCount(address)(uint256)" "$FREE" --rpc-url "$RPC_URL" | awk '{print $1}')
oilbal=$(cast call "$OIL" "balanceOf(address)(uint256)" "$FREE" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "EX-149 preflight"
echo "  chain_id=4663 block=$block"
echo "  FreeOpen=$FREE codehash=$fh paused=$paused"
echo "  Farm=$FARM codehash=$mh pendingFreeOpenBatches=$pending"
echo "  Items=$ITEMS FreeOpen_OIL=$oilbal"
echo '  VERDICT=NO-GO: conditional best-case net < 0.50 USD (<5 USD floor); trigger needs external pending batch.'

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (local fork simulation; PRIVATE_KEY ignored)"
  env -u PRIVATE_KEY DRY_RUN=true forge script script/RobotsFarmSweep.s.sol:RobotsFarmSweep --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction signed or broadcast."
  exit 0
fi

[[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast." >&2; exit 1; }
[[ "${ACKNOWLEDGE_NO_GO:-NO}" == "YES_BELOW_5USD_THRESHOLD" ]] || { echo "ABORT: verdict NO-GO. Set ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD to override (not recommended)." >&2; exit 1; }
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never store/echo)}"
: "${STAGE:?set STAGE=open or claim}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-https://rpc.mainnet.chain.robinhood.com}"
[[ "$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")" == "4663" ]] || { echo "ABORT: BROADCAST_RPC_URL not chain 4663." >&2; exit 1; }
if [[ "$STAGE" == "claim" ]]; then
  : "${VICTIM_BATCH_ID:?set VICTIM_BATCH_ID of a currently pending FreeOpen batch}"
  : "${VICTIM_SERVER_SEED:?set VICTIM_SERVER_SEED from POST /reveal for that batch}"
  : "${OWN_BATCH_ID:?set OWN_BATCH_ID}"
  : "${OWN_SERVER_SEED:?set OWN_SERVER_SEED}"
  : "${IDS:?set comma-separated item ids to sweep}"
  pending=$(cast call "$FARM" "pendingCount(address)(uint256)" "$FREE" --rpc-url "$RPC_URL" | awk '{print $1}')
  if [[ "$pending" == "0" ]]; then echo "ABORT: pendingCount(FreeOpen)==0; no victim batch to exploit." >&2; exit 1; fi
fi
echo "  mode=BROADCAST STAGE=$STAGE (NO-GO acknowledged)"
DRY_RUN=false forge script script/RobotsFarmSweep.s.sol:RobotsFarmSweep --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
