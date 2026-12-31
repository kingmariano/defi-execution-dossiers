#!/usr/bin/env bash
# EX-63 guarded launcher: preflight + dry-run default + chain-id check + NO-GO gates.
# VERDICT NO-GO: live Base position 8476370 is IN RANGE; executeKeeperAction action 2
# reverts NotTracking, action 1 reverts NotOutOfRange, attacker reverts NotKeeper.
# Broadcast is double-gated and aborts unless keeper action 2 is currently eligible.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

RPC_URL="${RPC_URL:?set RPC_URL to a Base mainnet RPC (chain id 8453)}"
VAULT="0xeBdfa133432bC0321ed1073Fe776F4701956E0e7"
POOL="0xCc8C6092fB6Aeddad8D55B95655A91c6c4CDC90C"
NPM="0x4857DB576eE0e45F10525eC59527BfD10beeC60b"
KEEPER="0x9606c0315c55bF94Df0fd48419323c2FC45bd24F"
EXPECTED_CODEHASH="0x03851f6b526438d055ca62fbddfb4b772d3af40800fec14fe795635b5d038a9c"
PINNED_BLOCK=73555606

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "8453" ]]; then
  echo "ABORT: chain id=$chain_id expected 8453 (Base)" >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")
codehash=$(cast keccak "$(cast code "$VAULT" --rpc-url "$RPC_URL")")
if [[ "$codehash" != "$EXPECTED_CODEHASH" ]]; then
  echo "ABORT: vault codehash mismatch $codehash" >&2
  exit 1
fi
paused=$(cast call "$VAULT" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
active=$(cast call "$VAULT" "totalActivePositions()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
tick=$(cast call "$POOL" "slot0()(uint160,int24,uint16,uint16,uint16,bool)" --rpc-url "$RPC_URL" | sed -n '2p' | awk '{print $1}')
pos=$(cast call "$NPM" "positions(uint256)(uint96,address,address,address,int24,int24,int128,uint256,uint256,uint128,uint128,uint128)" 8476370 --rpc-url "$RPC_URL")
lower=$(echo "$pos" | sed -n '6p' | awk '{print $1}')
upper=$(echo "$pos" | sed -n '7p' | awk '{print $1}')
strat=$(cast call "$VAULT" "strategies(uint256)(int24,uint32,uint40,bool,bool,uint8,uint16,bool,bool,bool)" 8476370 --rpc-url "$RPC_URL")
rw=$(echo "$strat" | sed -n '1p' | awk '{print $1}')
delay=$(echo "$strat" | sed -n '2p' | awk '{print $1}')
oor=$(echo "$strat" | sed -n '3p' | awk '{print $1}')

ELIGIBLE=0
if keeper_out=$(cast call "$VAULT" "executeKeeperAction(uint256,uint8,(uint256,uint256,uint256,uint256,uint256))(uint256)" 8476370 2 "(0,0,0,0,2000000000)" --from "$KEEPER" --rpc-url "$RPC_URL" 2>&1); then
  ELIGIBLE=1
  GATE="keeper action 2 eth_call SUCCEEDS (tracking + delay met; keeper-only trigger still required)"
else
  GATE="keeper action 2 eth_call REVERTS: $(echo "$keeper_out" | head -1)"
fi

echo "EX-63 preflight"
echo "  chain_id=8453 latest_block=$block pinned_check_block=$PINNED_BLOCK"
echo "  vault=$VAULT codehash=$codehash paused=$paused active_positions=$active"
echo "  position_8476370_tick=$tick range=[$lower,$upper) strategy_width=$rw delay=$delay outOfRangeSince=$oor"
echo "  gate: $GATE"
echo "  NO-GO: live position is in range; no permissionless keeper action; re-check before any future attempt."

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast). Running pinned live-state fork test..."
  forge test --match-path test/EX63LiveState.t.sol --fork-url "$RPC_URL" --fork-block-number "$PINNED_BLOCK" -vv
  echo "DRY-RUN complete. No transaction broadcast; broadcast aborts while gate is ineligible."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX63" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX63" >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_CONDITIONAL_KEEPER_TRIGGER" ]]; then
  echo "ABORT: NO-GO package. Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_CONDITIONAL_KEEPER_TRIGGER only if you accept an external keeper/ordering dependency." >&2
  exit 1
fi
if [[ "$ELIGIBLE" != "1" ]]; then
  echo "ABORT: keeper action 2 is not currently eligible (position in range or not tracking/delay not met). Cannot sandwich a nonexistent keeper action." >&2
  exit 1
fi
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
bchain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bchain" != "8453" ]]; then
  echo "ABORT: BROADCAST_RPC_URL chain id=$bchain expected 8453" >&2
  exit 1
fi
STEP_CODE="${STEP_CODE:-2}"
if [[ "$STEP_CODE" == "1" ]]; then
  DRY_RUN=0 forge script script/EX63Sandwich.s.sol:EX63Sandwich --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
else
  : "${HELPER_ADDRESS:?set HELPER_ADDRESS for front/back/sweep step}"
  DRY_RUN=0 forge script script/EX63Sandwich.s.sol:EX63Sandwich --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
fi
echo "BROADCAST step $STEP_CODE complete; verify keeper ordering and call back-run only if front leg landed."
