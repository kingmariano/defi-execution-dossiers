#!/usr/bin/env bash
# EX-153 P2PFlip selective-revert — guarded wrapper (Matchain, chain id 698).
# VERDICT: NO-GO (no_go): activeFlipCount=0 at fresh pin and no flip created since 2025-07-08
# (nextFlipId=460 unchanged); no victim flip exists to accept. Default mode is read-only.
# Never put keys in files or commands.
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL_EFF="${RPC_URL:-${MATCHAIN_RPC_URL:-https://rpc.matchain.io}}"
GAME=0xb71348d7035bC86bbb82471d2963789863E64b60
IMPL=0x035B9134c1e561c8436d6c940423d9618514c43d
USDT=0xB6dc6C8b71e88642cEAD3be1025565A9eE74d1C6
MAT=0x44a83a012B926853DFc1BBE2ec5BEf37126067e8
GAME_HASH=0x864cc9ad53b338b82da1f7cab85ab0b3d5c8861acb422b6fec63cf36234f36a6
IMPL_HASH=0xcdb4e00a657792a1cf835cd4a16836c56ee1b3c8a987541226e6cc0ae1fc5cbf
PIN_BLOCK="${PIN_BLOCK:-190099567}"
MODE="${1:---dry-run}"

preflight() {
  echo "== EX-153 P2PFlip preflight (read-only) =="
  local chain head ts hash
  chain=$(cast chain-id --rpc-url "$RPC_URL_EFF")
  [ "$chain" = "698" ] || { echo "ABORT: chain id $chain != 698 (Matchain)" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC_URL_EFF")
  ts=$(cast block "$head" --field timestamp --rpc-url "$RPC_URL_EFF")
  echo "chain_id=698 head_block=$head head_timestamp=$ts"
  hash=$(cast keccak "$(cast code $GAME --rpc-url "$RPC_URL_EFF")")
  [ "$hash" = "$GAME_HASH" ] || { echo "ABORT: proxy codehash changed: $hash" >&2; exit 1; }
  hash=$(cast keccak "$(cast code $IMPL --rpc-url "$RPC_URL_EFF")")
  [ "$hash" = "$IMPL_HASH" ] || { echo "ABORT: implementation codehash changed: $hash" >&2; exit 1; }
  echo "proxy/impl codehashes OK"
  local owner fee_bp active next_fee gasprice
  owner=$(cast call $GAME "owner()(address)" --rpc-url "$RPC_URL_EFF")
  fee_bp=$(cast call $GAME "feeBP()(uint256)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
  active=$(cast call $GAME "activeFlipCount()(uint256)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
  next_fee=$(cast call $GAME "nextFlipId()(uint256)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
  gasprice=$(cast gas-price --rpc-url "$RPC_URL_EFF")
  echo "owner=$owner feeBP=$fee_bp activeFlipCount=$active nextFlipId=$next_fee gasPriceWei=$gasprice"
  echo "native custody=$(cast balance $GAME --rpc-url "$RPC_URL_EFF") USDT custody=$(cast call $USDT 'balanceOf(address)(uint256)' $GAME --rpc-url "$RPC_URL_EFF")"
  echo "MIN_NATIVE_STAKE=$(cast call $GAME 'MIN_NATIVE_STAKE()(uint256)' --rpc-url "$RPC_URL_EFF") minERC20Stake_USDT=$(cast call $GAME 'minERC20Stake(address)(uint256)' $USDT --rpc-url "$RPC_URL_EFF")"
  if [ "$active" = "0" ]; then
    echo "NO ACTIVE VICTIM FLIP at head (activeFlipCount=0); exploit cannot execute until a third party creates one."
  fi
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Running fork verification at block $PIN_BLOCK (no broadcast)"
    forge test --fork-url "$RPC_URL_EFF" --fork-block-number "$PIN_BLOCK" \
      --match-path test/P2PFlipForkVerification.t.sol -vv
    echo "DRY-RUN COMPLETE. EX-153 is NO-GO (no_go): no active victim flip; protocol dormant since 2025-07-08."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    : "${FLIP_ID:?set FLIP_ID to a live active flip id}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast" >&2; exit 1; }
    [ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-153 is NO-GO (no active victim); set CONFIRM_NO_GO_OVERRIDE=YES only after confirming a live third-party flip exists" >&2; exit 1; }
    preflight
    ACTIVE=$(cast call $GAME "activeFlipCount()(uint256)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
    [ "$ACTIVE" != "0" ] || { echo "ABORT: activeFlipCount=0; no victim flip to accept" >&2; exit 1; }
    read -r -p "Type BROADCAST to attempt selective-revert accept of flip $FLIP_ID (reverts on loss; only gas spent): " ok
    [ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
    forge script src/P2PFlipAttack.s.sol:P2PFlipAttack \
      --rpc-url "$RPC_URL_EFF" --broadcast --slow -vvvv
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast] (export RPC_URL; for broadcast also PRIVATE_KEY, FLIP_ID, CONFIRM_BROADCAST=YES, CONFIRM_NO_GO_OVERRIDE=YES, optional HELPER_ADDRESS)" >&2
    exit 2
    ;;
esac
