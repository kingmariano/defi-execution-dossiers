#!/usr/bin/env bash
# EX-120 Rivera Money guarded launcher (Telos EVM, chain id 40).
# Default is --dry-run: runs full local Foundry simulation (attack + 10-day warp + exit), no broadcast.
# --broadcast requires PRIVATE_KEY, CONFIRM_BROADCAST=YES_I_UNDERSTAND, and explicit public-RPC acknowledgement.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
STAGE="${STAGE:-attack}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) MODE="--dry-run"; shift ;;
    --broadcast) MODE="--broadcast"; shift ;;
    --stage) STAGE="${2:?missing stage}"; shift 2 ;;
    *) echo "Usage: $0 [--dry-run|--broadcast] [--stage attack|exit]" >&2; exit 2 ;;
  esac
done
export STAGE

RPC_URL="${RPC_URL:-https://rpc.telos.net}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"

VAULT="0x67e07BFfce318ADbA7b08618CBf4B8E271499197"
STRATEGY="0x6c6775C38974eB57d06E710020fFF78512BcBfB6"
POOL="0xF9a8400FA03316aF5f49654D43676f8A29B164DC"
STLOS="0xB4B01216a5Bc8F1C8A33CD990A1239030E60C905"
WTLOS="0xD102cE6A4dB07D247fcc28F366A623Df0938CA9E"
ESCROW="0x95F5713A1422Aa3FBD3DCB8D553945C128ee3855"
USDCe="0xF1815bd50389c46847f0Bda824eC8da914045D14"
OKU="0xA89C1C7d0975f1A98442E96e18a292982B12b3CD"

EXPECT_VAULT="0xc5c8cdc42882421eac7cd021533e526d9cf9aababdd1c5ba0f6835714d5bf995"
EXPECT_STRAT="0xeba579c47548dca03752d0b36c5ef8209d5eb77be2eaed9e4255b7e3fe900a44"
EXPECT_POOL="0xa671931db07d0d7874d1bcacd0b4391d9f64802d0b2e3a609cb0839513ba2b86"
EXPECT_STLOS="0x467490fe14b651d3c2c2602fdb27e44f5aa144a53336eec7bc1bda0fa665f769"
EXPECT_WTLOS="0xd01c4ac26f597825d3486085394e31e27b6fca42494f039e270bde9ba584e8be"
EXPECT_ESCROW="0x14ead0e408d380ca441807276a2a82abf7af1d251fe5661c9a3a650112637f26"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "40" ]]; then echo "ABORT: RPC_URL chain id=$chain_id expected 40 (Telos EVM)" >&2; exit 1; fi
block=$(cast block-number --rpc-url "$RPC_URL")

for pair in \
  "$VAULT:$EXPECT_VAULT:vault" "$STRATEGY:$EXPECT_STRAT:strategy" "$POOL:$EXPECT_POOL:pool" \
  "$STLOS:$EXPECT_STLOS:stlos" "$WTLOS:$EXPECT_WTLOS:wtlos" "$ESCROW:$EXPECT_ESCROW:escrow"; do
  IFS=: read -r addr expect name <<<"$pair"
  got=$(cast keccak "$(cast code "$addr" --rpc-url "$RPC_URL")")
  if [[ "$got" != "$expect" ]]; then echo "ABORT: codehash mismatch $name $addr got=$got expected=$expect" >&2; exit 1; fi
done

PAUSED=$(cast call "$STRATEGY" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$PAUSED" != "false" ]]; then echo "ABORT: strategy paused=$PAUSED" >&2; exit 1; fi
TICK_L=$(cast call "$STRATEGY" "tickLower()(int24)" --rpc-url "$RPC_URL" | awk '{print $1}')
TICK_U=$(cast call "$STRATEGY" "tickUpper()(int24)" --rpc-url "$RPC_URL" | awk '{print $1}')
TOKEN_ID=$(cast call "$STRATEGY" "tokenID()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
TA=$(cast call "$VAULT" "totalAssets()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
TS=$(cast call "$VAULT" "totalSupply()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
LOCK=$(cast call "$ESCROW" "lockDuration()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
TOKEN0=$(cast call "$POOL" "token0()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
TOKEN1=$(cast call "$POOL" "token1()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$TICK_L" != "1620" || "$TICK_U" != "2220" || "$TOKEN_ID" != "5637" ]]; then
  echo "ABORT: strategy range/tokenID changed ticks=$TICK_L/$TICK_U tokenID=$TOKEN_ID" >&2; exit 1
fi
if [[ "$LOCK" != "864000" ]]; then echo "ABORT: escrow lockDuration=$LOCK expected 864000" >&2; exit 1; fi
if [[ "${TOKEN0,,}" != "0xb4b01216a5bc8f1c8a33cd990a1239030e60c905" || "${TOKEN1,,}" != "0xd102ce6a4db07d247fcc28f366a623df0938ca9e" ]]; then
  echo "ABORT: Algebra pool tokens changed token0=$TOKEN0 token1=$TOKEN1" >&2; exit 1
fi

echo "EX-120 preflight stage=$STAGE mode=$MODE"
echo "  chain_id=40 block=$block"
echo "  vault=$VAULT totalAssets=$TA totalSupply=$TS strategy=$STRATEGY ticks=$TICK_L/$TICK_U tokenID=$TOKEN_ID paused=$PAUSED"
echo "  stlos=$STLOS escrow=$ESCROW lockDuration=$LOCK pool=$POOL tokens=$TOKEN0/$TOKEN1"

if [[ "$STAGE" == "attack" ]]; then
  USDC_IN="${USDC_IN:-425000000}"
  while [[ $# -gt 0 ]]; do shift; done
  if [[ -z "${ATTACKER_ADDRESS:-}" ]]; then
    if [[ "$MODE" == "--broadcast" ]]; then
      : "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
      ATTACKER_ADDRESS=$(cast wallet address --private-key "$PRIVATE_KEY")
    else
      ATTACKER_ADDRESS="0x000000000000000000000000000000000000bEEF"
    fi
  fi
  BAL=$(cast call "$USDCe" "balanceOf(address)(uint256)" "$ATTACKER_ADDRESS" --rpc-url "$RPC_URL" | awk '{print $1}')
  echo "  attacker=$ATTACKER_ADDRESS USDCe_balance=$BAL USDC_IN=$USDC_IN expected_wtlos_out~60478.509 (>=60000 required)"
  if [[ "$MODE" == "--broadcast" ]]; then
    if [[ "$BAL" -lt "$USDC_IN" ]]; then echo "ABORT: attacker USDCe balance $BAL < USDC_IN $USDC_IN" >&2; exit 1; fi
  fi
elif [[ "$STAGE" == "exit" ]]; then
  : "${EXECUTOR_ADDRESS:?set EXECUTOR_ADDRESS to the deployed RiveraExecutor address}"
  ESC_BAL=$(cast call "$ESCROW" "balanceOf(address)(uint256)" "$EXECUTOR_ADDRESS" --rpc-url "$RPC_URL" | awk '{print $1}')
  CODE=$(cast code "$EXECUTOR_ADDRESS" --rpc-url "$RPC_URL")
  echo "  executor=$EXECUTOR_ADDRESS escrow_balance_tlos=$ESC_BAL code_len=${#CODE}"
  if [[ "$MODE" == "--broadcast" && "$CODE" == "0x" ]]; then echo "ABORT: EXECUTOR_ADDRESS has no code" >&2; exit 1; fi
  if [[ "$MODE" == "--broadcast" && "$ESC_BAL" == "0" ]]; then echo "ABORT: no escrow balance for executor" >&2; exit 1; fi
else
  echo "ABORT: unknown stage $STAGE" >&2; exit 2
fi

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast). Running forge script simulation (full attack + warp 10d + exit)..."
  DRY_RUN=1 STAGE="$STAGE" forge script script/EX120Rivera.s.sol:EX120Rivera --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete. No transaction broadcast."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast" >&2; exit 1
fi
if [[ "${ALLOW_PUBLIC_RPC:-}" != "YES_I_UNDERSTAND" && "$BROADCAST_RPC_URL" == "https://rpc.telos.net" ]]; then
  echo "ABORT: Telos has no verified Flashbots/MEV-Blocker private relay; broadcasting via default public RPC requires explicit ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND (mitigation: atomic single-tx executor; use your own/BP RPC if available)." >&2
  exit 1
fi
bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bcast_chain" != "40" ]]; then echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain expected 40" >&2; exit 1; fi
echo "  broadcast_rpc=$BROADCAST_RPC_URL chain=40 CONFIRM_BROADCAST accepted; broadcasting stage=$STAGE..."
DRY_RUN=0 STAGE="$STAGE" ATTACKER_ADDRESS="$ATTACKER_ADDRESS" \
  forge script script/EX120Rivera.s.sol:EX120Rivera --rpc-url "$BROADCAST_RPC_URL" --broadcast -vv
echo "BROADCAST complete for stage $STAGE. Explorer: https://www.teloscan.io/address/$VAULT"
