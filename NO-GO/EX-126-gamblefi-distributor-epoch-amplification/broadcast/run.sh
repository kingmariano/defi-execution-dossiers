#!/usr/bin/env bash
# EX-126 GambleFi (Cronos, chain id 25) guarded launcher.
# Default = DRY-RUN (fork simulation at pinned block, no broadcast; simulator sender funded locally).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL (own node/private endpoint).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (own Cronos node/private endpoint; no public relay exists)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit or echo it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required for preflight/read/simulation" >&2; exit 2; }

DIST=0x472B99F725A5000FF7d3CF22bc4F11c9Ec099E41
BETIFY=0xD465b6B4937D768075414D413e981Af0b49349Cc
BETSLIP=0x661AeCc6B62497cEad3d06eB4218743d55C5FA10
STAKING=0x335CAC92af7015BE7802170B62Ebc4C74900484d
TREASURY=0x596a6DFf0CF36fABf75EDeB6aA2992C950Ff14bA
PAIR_DAI=0x76f0ADfff61Fd9a542a36a98b96909Ec7D3a8C53
PAIR_MMF=0xe2c5275d86D2fB860F19a2CbBED9967d39AA73e8

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "25" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 25 (Cronos)" >&2; exit 2; }
check_hash() { local addr=$1 expected=$2 label=$3; local h; h="$(cast code "$addr" --rpc-url "$RPC_URL" | cast keccak)"; [[ "$h" == "$expected" ]] || { echo "ABORT: $label bytecode hash changed: $h" >&2; exit 2; }; }
check_hash "$BETIFY" 0x4678795deaf48169c5b49011b590ad602eb2674a6cb7a640cd712a6781a9ddf5 BETIFY
check_hash "$BETSLIP" 0xde9c48909dd89754fa9ee5d799dd5a7e9acc9689640c6b56d18d7205732c15f7 BETSLIP
check_hash "$STAKING" 0x73c45352dd57c3ccab73e3caa9e710f47ffefddafee4b904c72bc88f6dede9d7 STAKING
check_hash "$DIST" 0xbcf327ca4f6d872c120821fe3cc4f9670aa61c4c1a61c09f910e2b81081d9ebc DISTRIBUTOR
check_hash "$TREASURY" 0x03ca57c9c72c6b077e94c155882da44c476e7b04fdda8ba12f31bdfc4f0d1b0e TREASURY
check_hash "$PAIR_DAI" 0xfd700653f2d11e8d1caa7967dd00565b353d020c1e318ad65b8772e0421c8045 PAIR_BETIFY_DAI
check_hash "$PAIR_MMF" 0xfd700653f2d11e8d1caa7967dd00565b353d020c1e318ad65b8772e0421c8045 PAIR_BETIFY_MMF

NEXT="$(cast call "$DIST" 'nextEpochTime()(uint32)' --rpc-url "$RPC_URL" | awk '{print $1}')"
NOW="$(cast block latest --rpc-url "$RPC_URL" | awk '/^timestamp/ {print $2; exit}')"
EPOCHS=$(( (NOW - NEXT) / 28800 ))
export LOOP_COUNT="${LOOP_COUNT:-1400}"
export BUY_DAI_WEI="${BUY_DAI_WEI:-20000000000000000000}"
export MMF_FRAC_BPS="${MMF_FRAC_BPS:-4000}"
export SLIPPAGE_BPS="${SLIPPAGE_BPS:-100}"
(( EPOCHS >= LOOP_COUNT )) || { echo "ABORT: stale epochs remaining $EPOCHS < LOOP_COUNT $LOOP_COUNT" >&2; exit 2; }
echo "Preflight: chain=25 nextEpochTime=$NEXT now=$NOW staleEpochs=$EPOCHS LOOP_COUNT=$LOOP_COUNT BUY_DAI_WEI=$BUY_DAI_WEI MMF_FRAC_BPS=$MMF_FRAC_BPS SLIPPAGE_BPS=$SLIPPAGE_BPS"

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "25" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 25" >&2; exit 2; }
  SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
  BAL="$(cast call 0xF2001B145b43032AAF5Ee2884e456CCd805F677D 'balanceOf(address)(uint256)' "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
  (( BAL >= BUY_DAI_WEI )) || { echo "ABORT: sender $SENDER DAI balance $BAL < BUY_DAI_WEI $BUY_DAI_WEI; fund DAI + CRO first" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via private/own RPC; no keys printed."
  forge script script/Attack.s.sol:Attack --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
else
  echo "DRY-RUN MODE: simulating full path at fork block 113834900 with locally funded simulator sender; nothing will be broadcast."
  SIM_FUND=true forge script script/Attack.s.sol:Attack --rpc-url "$RPC_URL" --fork-block-number 113834900 --skip-simulation -vvvv
fi
