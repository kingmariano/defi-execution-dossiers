#!/usr/bin/env bash
# EX-107 Super DCA legacy gauge duplicate-pool package (Unichain / chain id 130).
# Default = DRY-RUN local simulation (no broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL.
# ACTION=setup (default) or ACTION=trigger (requires HELPER_ADDRESS); wait ~60-400s between them to accrue DCA.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
ACTION="${ACTION:-setup}"
RECIPIENT="${RECIPIENT:-}"
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (Unichain sequencer https://mainnet-sequencer.unichain.org or private relay)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required for preflight/simulation" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "130" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 130 (Unichain)" >&2; exit 2; }
SIGNER="$(cast wallet address --private-key "$PRIVATE_KEY")"
DCA=0xb1599CDE32181f48f89683d3C5Db5C5D2C7C93cc
OLD=0xdB5c81D1d9cAB87482372863053455526629BA80
NEW=0x8E89b081498095669007DA306dCd7Ce7cab43A80
OWNER="$(cast call $DCA 'owner()(address)' --rpc-url "$RPC_URL")"
[[ "${OWNER,,}" == "${OLD,,}" ]] || { echo "ABORT: DCA owner changed to $OWNER (old gauge no longer has mint rights)" >&2; exit 2; }
MINT_RATE="$(cast call $OLD 'mintRate()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$MINT_RATE" =~ ^[0-9]+$ ]] && python3 -c "import sys; sys.exit(0 if int('$MINT_RATE')>0 else 1)" || { echo "ABORT: old gauge mintRate is zero" >&2; exit 2; }
TOTAL_STAKED="$(cast call $OLD 'totalStakedAmount()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
ETH_BUCKET="$(cast call $OLD 'tokenRewardInfos(address)((uint256,uint256))' 0x0000000000000000000000000000000000000000 --rpc-url "$RPC_URL" | head -1)"
USDC_BUCKET="$(cast call $OLD 'tokenRewardInfos(address)((uint256,uint256))' 0x078D782b760474a361dDA0AF3839290b0EF57AD6 --rpc-url "$RPC_URL" | head -1)"
echo "Signer: $SIGNER"
echo "Preflight OK: chain=130 DCAOwner=$OWNER mintRate=$MINT_RATE totalStaked=$TOTAL_STAKED ethBucket=$ETH_BUCKET usdcBucket=$USDC_BUCKET action=$ACTION"

if [[ "$ACTION" == "trigger" ]]; then
  [[ -n "${HELPER_ADDRESS:-}" ]] || { echo "ABORT: ACTION=trigger requires HELPER_ADDRESS from setup" >&2; exit 2; }
  [[ -n "$RECIPIENT" ]] || RECIPIENT="$SIGNER"
  [[ "$RECIPIENT" =~ ^0x[0-9a-fA-F]{40}$ ]] || { echo "ABORT: RECIPIENT invalid address" >&2; exit 2; }
  [[ "$MODE" == "broadcast" ]] || echo "NOTE: dry-run trigger will use HELPER_ADDRESS on fork; if helper was only simulated in prior run it will not exist on-chain."
else
  [[ "$ACTION" == "setup" ]] || { echo "ABORT: ACTION must be setup or trigger" >&2; exit 2; }
fi

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "130" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 130" >&2; exit 2; }
  if [[ "$ACTION" == "trigger" ]]; then
    # optional wait to accrue DCA; default 0, recommended 60-400s
    WAIT_SECONDS="${WAIT_SECONDS:-0}"
    [[ "$WAIT_SECONDS" =~ ^[0-9]+$ ]] || { echo "ABORT: WAIT_SECONDS numeric" >&2; exit 2; }
    if (( WAIT_SECONDS > 0 )); then echo "Sleeping ${WAIT_SECONDS}s to accrue rewards..."; sleep "$WAIT_SECONDS"; fi
  fi
  echo "LIVE BROADCAST MODE via private RPC; keys read from env only."
  DRY_RUN=0 CONFIRM_BROADCAST=YES ACTION="$ACTION" HELPER_ADDRESS="${HELPER_ADDRESS:-}" RECIPIENT="$RECIPIENT" \
    forge script script/Execute.s.sol:Execute --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
else
  echo "DRY-RUN MODE: local simulation on fork at RPC_URL; no transaction will be broadcast."
  DRY_RUN=1 CONFIRM_BROADCAST= ACTION="$ACTION" HELPER_ADDRESS="${HELPER_ADDRESS:-}" RECIPIENT="$RECIPIENT" \
    forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vvvv
fi
