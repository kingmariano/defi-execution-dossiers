#!/usr/bin/env bash
# Guarded execution wrapper for EX-44 Antseed PositionInit drain (Base mainnet, chainId 8453).
# Default mode = DRY RUN simulation (no transactions sent).
# Broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX44 plus PRIVATE_KEY/RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL (use private Base endpoint, e.g. https://base.merkle.io)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY (never commit)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "8453" ]; then
  echo "ABORT: chain id $CHAIN_ID != 8453" >&2; exit 1
fi

PI=0xB68AD13b681319fcEB6b0A640c2fd96C0138CBc8
ANTS=0xa87EE81b2C0Bc659307ca2D9ffdC38514DD85263
STAKING=0x3652E6B22919bd322A25723B94BB207602E5c8e6
POOLS=0x8Bf4d39AA13F3CB03F87D9500767fBc4D0940652

code_len="$(cast code "$PI" --rpc-url "$RPC_URL" | wc -c)"
[ "$code_len" -gt 10 ] || { echo "ABORT: PositionInit has no code" >&2; exit 1; }

pot="$(cast call "$ANTS" 'balanceOf(address)(uint256)' "$PI" --rpc-url "$RPC_URL" | awk '{print $1}')"
remaining="$(cast call "$PI" 'remainingInits()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
end_epoch="$(cast call "$PI" 'initEndEpoch()(uint64)' --rpc-url "$RPC_URL" | awk '{print $1}')"
epoch="$(cast call "$POOLS" 'currentEpoch()(uint64)' --rpc-url "$RPC_URL" | awk '{print $1}')"
slash="$(cast call "$STAKING" 'slashing()(address)' --rpc-url "$RPC_URL" | awk '{print $1}')"

echo "preflight: pot=$pot remaining=$remaining initEndEpoch=$end_epoch epoch=$epoch slashing=$slash"
[ "$pot" = "51000000000000000000" ] || { echo "ABORT: pot != 51e18" >&2; exit 1; }
[ "$remaining" = "51" ] || { echo "ABORT: remainingInits != 51" >&2; exit 1; }
[ "$end_epoch" = "126" ] || { echo "ABORT: initEndEpoch != 126" >&2; exit 1; }
[ "$epoch" = "36" ] || { echo "ABORT: epoch != 36" >&2; exit 1; }
case "$slash" in
  0x0000000000000000000000000000000000000000) ;;
  *) echo "ABORT: slashing is set ($slash)" >&2; exit 1;;
esac

if [ "${CONFIRM_BROADCAST:-}" = "YES_I_UNDERSTAND_EX44" ]; then
  case "$RPC_URL" in
    *mainnet.base.org*|*publicnode.com*|*drpc.org*|*blastapi.io*)
      if [ "${ALLOW_PUBLIC_RPC:-}" != "YES_I_UNDERSTAND" ]; then
        echo "ABORT: refusing broadcast over public RPC; use https://base.merkle.io or set ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND" >&2
        exit 1
      fi;;
  esac
  echo "BROADCASTING (confirmed) via $RPC_URL ..."
  forge script script/Drain.s.sol:DrainScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY RUN (no --broadcast). Simulating against live state ..."
  forge script script/Drain.s.sol:DrainScript --rpc-url "$RPC_URL" -vvvv
  echo "Dry run complete. To broadcast: CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX44 bash run.sh"
fi
