#!/usr/bin/env bash
# EX-194 Crack & Stack (Taiko mainnet, chain id 167000) — guarded preflight/dry-run/broadcast.
# Default is simulation (forge script WITHOUT --broadcast). No keys printed or written.
# EX-194 is NO-GO: requires an allowlisted EOA key (100,230 EOAs, none ours) AND gross $0.4565 < $5.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="dryrun"
for arg in "$@"; do
  case "$arg" in
    --preflight) MODE="preflight" ;;
    --dry-run|--simulate) MODE="dryrun" ;;
    --broadcast) MODE="broadcast" ;;
    -h|--help)
      echo "Usage: RPC_URL=... ./submit.sh [--preflight|--dry-run|--broadcast]"
      echo "Broadcast requires: PRIVATE_KEY (allowlisted EOA), CONFIRM_BROADCAST=YES_EX194, CONFIRM_NO_GO_OVERRIDE=YES"
      exit 0 ;;
    *) echo "Unknown argument: $arg" >&2; exit 2 ;;
  esac
done
sanitize() { sed -E 's#https?://[^[:space:]"'"'"']+#<rpc-url>#g'; }

: "${RPC_URL:?set RPC_URL (Taiko mainnet, chain id 167000)}"
REWARDS="0x12689b6ddE632E69fBAA70d066f86aC9fDd33dd1"
TAIKO="0xA9d23408b9bA935c230493c40C73824Df71A0975"
EXPECTED_IMPL="0x" # Rewards is non-proxy Ownable; check codehash via cast code keccak
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[ "$CHAIN_ID" = "167000" ] || { echo "ABORT: chain id $CHAIN_ID != 167000" >&2; exit 1; }
BLOCK="$(cast block-number --rpc-url "$RPC_URL")"
CODE="$(cast code "$REWARDS" --rpc-url "$RPC_URL")"
[ "${#CODE}" -gt 2 ] || { echo "ABORT: no code at Rewards" >&2; exit 1; }
CODEHASH="$(cast keccak "$CODE")"
[ "$(echo "$CODEHASH" | tr 'A-F' 'a-f')" = "0x573649da24e2db32c758abffdb62dbbaeb0de43ede3f2a1878583c2c2c3df0c2" ] || { echo "ABORT: Rewards codehash $CODEHASH changed (upgraded?)" >&2; exit 1; }
ETH_BAL="$(cast balance "$REWARDS" --rpc-url "$RPC_URL")"
TAIKO_BAL="$(cast call "$TAIKO" "balanceOf(address)(uint256)" "$REWARDS" --rpc-url "$RPC_URL" | awk '{print $1}')"
python3 -c 'import sys; sys.exit(0 if int(sys.argv[1]) > 0 else 1)' "$ETH_BAL" || { echo "ABORT: Rewards ETH balance zero (already drained)" >&2; exit 1; }
python3 -c 'import sys; sys.exit(0 if int(sys.argv[1]) > 0 else 1)' "$TAIKO_BAL" || { echo "ABORT: Rewards TAIKO balance zero (already drained)" >&2; exit 1; }
OWNER="$(cast call "$REWARDS" "owner()(address)" --rpc-url "$RPC_URL")"
echo "preflight: chain=167000 block=$BLOCK codehash=$CODEHASH rewards_ETH_wei=$ETH_BAL rewards_TAIKO_wei=$TAIKO_BAL owner=$OWNER"

if [ "$MODE" = "preflight" ]; then
  echo "preflight: OK (read-only). No key used."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY env (must be an allowlisted EOA; never printed)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
echo "signer=$SENDER (key from env; never printed)"
ALLOWED="$(cast call "$REWARDS" "allowedAccounts(address)(bool)" "$SENDER" --rpc-url "$RPC_URL")"
if [ "$ALLOWED" != "true" ]; then
  echo "ABORT: signer $SENDER is NOT allowlisted (allowedAccounts=false). EX-194 requires one of 100,230 allowlisted EOAs; not permissionlessly obtainable." >&2
  exit 1
fi

if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES_EX194" ]; then
    echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_EX194" >&2; exit 1
  fi
  if [ "${CONFIRM_NO_GO_OVERRIDE:-}" != "YES" ]; then
    echo "ABORT: EX-194 is NO-GO (gross \$0.4565 < \$5 + allowlist role gate). Set CONFIRM_NO_GO_OVERRIDE=YES only for diagnostic replay by an allowlisted key." >&2; exit 1
  fi
fi

export RPC_URL PRIVATE_KEY
cd "$SCRIPT_DIR"
if [ "$MODE" = "broadcast" ]; then
  echo "broadcast: confirmed; sending single tx to RewardsCrackAndStack (prefer trusted/own Taiko RPC; public mempool exists)"
  forge script script/CrackStack.s.sol:CrackStackScript --rpc-url "$RPC_URL" --broadcast -vv 2>&1 | sanitize
else
  echo "dry-run: simulating with forge script WITHOUT --broadcast (nothing is sent)"
  forge script script/CrackStack.s.sol:CrackStackScript --rpc-url "$RPC_URL" -vv 2>&1 | sanitize
fi
