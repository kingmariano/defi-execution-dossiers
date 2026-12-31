#!/usr/bin/env bash
# Guarded launcher for EX-42 (Arrowfarm spcx-usdg JIT fee capture, Robinhood Chain chain id 4663).
# Default mode is --dry-run (simulation only; PRIVATE_KEY is ignored/unset).
# STAGE=deposit (default) buys SPCX and deposits into the vault; STAGE=exit withdraws and sells
# after the external keeper harvest + 1h unlock. The keeper harvest cannot be triggered by us.
# NEVER broadcast unless CONFIRM_BROADCAST=YES and ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_KEEPER_GATE
# are both set AND PRIVATE_KEY is present. Verdict is NO-GO (keeper-only harvest gate).
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
if [[ $# -gt 0 ]]; then
  case "$1" in
    --dry-run|--broadcast) MODE="$1"; shift ;;
    *) echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2 ;;
  esac
fi

VAULT="0x71B146Ab3824683e0e928d114CCe9CF95BF6CD5f"
STRAT="0x0D86129112Bc7F6193240b668B527Fa520119530"
POOL="0xc61284332117c3FB23A2A56cceFFD07F7aF60029"
SPCX="0x4a0E65A3EcceC6dBe60AE065F2e7bb85Fae35eEa"
USDG="0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168"
FACTORY="0xd626504db63FBe10Ea98a99f52717c5315e9eD46"
KEEPER="0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9"
EXPECTED_VAULT_HASH="0x490705fe2af134526d2a08f804c534e11eff8ac2ea4f48aa0e7defb339e462fd"
EXPECTED_STRAT_HASH="0x9e139ba5d2ce32d103b190f3ae2dc5645f7dd5e0f547e96a41b95a6a693dad82"
STAGE="${STAGE:-deposit}"

: "${RPC_URL:?set RPC_URL to a Robinhood Chain (chain id 4663) RPC endpoint; never embed key-bearing URLs in files}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "4663" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 4663 (Robinhood Chain)." >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")
vh=$(cast keccak "$(cast code "$VAULT" --rpc-url "$RPC_URL")")
sh=$(cast keccak "$(cast code "$STRAT" --rpc-url "$RPC_URL")")
if [[ "$vh" != "$EXPECTED_VAULT_HASH" || "$sh" != "$EXPECTED_STRAT_HASH" ]]; then
  echo "ABORT: codehash mismatch vault=$vh strategy=$sh." >&2
  exit 1
fi
f0=$(cast call "$STRAT" "fees0()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
f1=$(cast call "$STRAT" "fees1()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
lh=$(cast call "$STRAT" "lastHarvest()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
df=$(cast call "$VAULT" "depositFee()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
calm=$(cast call "$STRAT" "isCalm()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
is_reb=$(cast call "$FACTORY" "rebalancers(address)(bool)" "$KEEPER" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$f0" == "0" || "$f1" == "0" ]]; then
  echo "ABORT: pending fees are zero (fees0=$f0 fees1=$f1); bug economics gone." >&2
  exit 1
fi

echo "EX-42 preflight"
echo "  chain_id=4663 block=$block"
echo "  vault=$VAULT codehash=$vh"
echo "  strategy=$STRAT codehash=$sh"
echo "  pool=$POOL SPCX=$SPCX USDG=$USDG"
echo "  fees0_SPCX=$f0 fees1_USDG=$f1 lastHarvest=$lh depositFee_bps=$df isCalm=$calm"
echo "  keeper=$KEEPER isRebalancer=$is_reb"
echo "  VERDICT=NO-GO: harvest(uint256) is StrategyFactory.rebalancers-only (keeper), not permissionless;"
echo "                  lastHarvest stale ~18 days; attacker cannot manufacture the trigger."

if [[ "$MODE" == "--dry-run" ]]; then
  if [[ -z "${SENDER:-}" ]]; then
    echo "ABORT: set SENDER to your address for the read-only dry-run simulation." >&2
    exit 1
  fi
  echo "  mode=DRY_RUN STAGE=$STAGE (local simulation only; PRIVATE_KEY is deliberately ignored)."
  env -u PRIVATE_KEY STAGE="$STAGE" SENDER="$SENDER" \
    forge script script/ArrowfarmJit.s.sol:ArrowfarmJit --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction signed or broadcast."
  exit 0
fi

if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast." >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-NO}" != "YES_I_UNDERSTAND_KEEPER_GATE" ]]; then
  echo "ABORT: verdict is NO-GO (keeper-only harvest). Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_KEEPER_GATE and CONFIRM_BROADCAST=YES to override (not recommended)." >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in the environment for broadcast (never commit or echo it)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-https://rpc.mainnet.chain.robinhood.com}"
bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bcast_chain" != "4663" ]]; then
  echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain, expected 4663." >&2
  exit 1
fi
echo "  mode=BROADCAST STAGE=$STAGE (CONFIRM_BROADCAST=YES; NO-GO acknowledged)."
forge script script/ArrowfarmJit.s.sol:ArrowfarmJit \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
echo "BROADCAST submitted for STAGE=$STAGE. Keeper must call harvest; attacker cannot trigger it."
