#!/usr/bin/env bash
# EX-71 Drops liquidation-proxy extraRepayAmount guarded launcher.
# Default mode is --dry-run (read-only preflight / forge simulation, never --broadcast).
# VERDICT NO-GO: at live state D1-ETH cash is dust; expected liquid net is ~$0.75 (< $5).
# Never put a key or key-bearing RPC URL in this file or in any report.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
STAGE="${EX71_STAGE:-drain}"
FORK_SIM=0

usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--fork-sim] [--stage drain|redeem]
Env vars (names only): RPC_URL (required; chain id must be 1), PRIVATE_KEY (broadcast or
  optional dry-run simulation), FORK_URL (optional fork-sim RPC; defaults to RPC_URL),
  FORK_BLOCK (optional; default 26682631), EX71_STAGE=drain|redeem,
  EX71_BORROW_USDT=0|1000000 (default 0; 1 USDT is the entire D1-USDT cash),
  EX71_RUNNER (required for recover/realization with EX71_STAGE=redeem),
  EX71_REPAY_USDT (optional USDT repay units for redeem stage),
  CONFIRM_BROADCAST=YES_BROADCAST_EX71 (required for --broadcast),
  EX71_ALLOW_NO_GO=YES_I_UNDERSTAND_NO_GO (required to broadcast while cash < seized claim).
Private submission: set RPC_URL to REDACTED (Flashbots Protect) or
  https://rpc.mevblocker.io before --broadcast. Do not use a public mempool.
USAGE
}
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --stage) shift; STAGE="${1:-}" ;;
    --help|-h) usage; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
case "$STAGE" in drain|redeem) ;; *) echo "ABORT: EX71_STAGE must be drain or redeem" >&2; exit 2;; esac
: "${RPC_URL:?ABORT: export RPC_URL (Ethereum mainnet RPC; no key is stored here)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "1" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 1 (Ethereum mainnet)" >&2; exit 1
fi

PROXY=0x11FF91f17E43C2C5C241850d261CaE5Febb9B439
PROXY_IMPL=0x55666407d146e19B0Ca5F618Ee29566C157c5d95
COMPTROLLER=0xB70FB69a522ed8D4613C4C720F91F93a836EE2f5
COMPTROLLER_IMPL=0xbE36092d081B25BE69777fA05C51F96fC6D91f23
D1_ETH=0xD72929e284E8bc2f7458A6302bE961B91bccB339
D1_USDC=0x7489c6BaAba57d9a431642b26E034aCD191039f7
D1_USDT=0xb4F88dc4783D7395bBC1B8cE64C66580Cde3c13A
VICTIM=0xAc9d7336eC3DF01596bD3bF20Ff53ACc66bb4761

check_hash() {
  local addr="$1" expected="$2" label="$3"
  local code hash
  code="$(cast code --rpc-url "$RPC_URL" "$addr")"
  hash="$(cast keccak "$code")"
  if [ "$hash" != "$expected" ]; then
    echo "ABORT: $label codehash mismatch: got $hash expected $expected" >&2; exit 1
  fi
}
check_hash "$PROXY" 0x51ba61a472e6d5093bbe86e17892199401fdc0e831ec99ff420bf15c21bec050 "liquidation proxy"
check_hash "$PROXY_IMPL" 0x9f644358c0eae21ad3616d47ed451e1c5ae7cf9bcf25fb1ce1a162bccebbf583 "NFTLiquidationG1 impl"
check_hash "$COMPTROLLER" 0xec8f3dafa73f9719b30274fee27702b446f56ba544aa9993d757e35a25aaac58 "Comptroller proxy"
check_hash "$COMPTROLLER_IMPL" 0x479afe7677db3b84b69a8af52132b396639ae1e41c4747257c1e565322c11d43 "ComptrollerG3LiquidationMain impl"
check_hash "$D1_ETH" 0x553bc4b76d069389da475d47fd08b5614bd873bf7f127c2553f4c1d520fd589b "D1-ETH"
check_hash "$D1_USDC" 0x38ce00555fa4f2df3542f510a246918b9169d78267bc6b8f6cb6dce452a835e7 "D1-USDC"

EXTRA="$(cast call --rpc-url "$RPC_URL" "$PROXY" 'extraRepayAmount()(uint256)' | awk '{print $1}')"
ISNFT="$(cast call --rpc-url "$RPC_URL" "$PROXY" 'isNFTLiquidation()(bool)' | awk '{print $1}')"
SEIZEPAUSED="$(cast call --rpc-url "$RPC_URL" "$COMPTROLLER" 'seizeGuardianPaused()(bool)' | awk '{print $1}')"
VICTIM_CETH="$(cast call --rpc-url "$RPC_URL" "$D1_ETH" 'balanceOf(address)(uint256)' "$VICTIM" | awk '{print $1}')"
CASH="$(cast call --rpc-url "$RPC_URL" "$D1_ETH" 'getCash()(uint256)' | awk '{print $1}')"
ER="$(cast call --rpc-url "$RPC_URL" "$D1_ETH" 'exchangeRateStored()(uint256)' | awk '{print $1}')"
USDT_CASH="$(cast call --rpc-url "$RPC_URL" "$D1_USDT" 'getCash()(uint256)' | awk '{print $1}')"
[ "$EXTRA" = "0" ] || { echo "ABORT: proxy extraRepayAmount=$EXTRA (not 0)" >&2; exit 1; }
[ "$ISNFT" = "true" ] || { echo "ABORT: proxy isNFTLiquidation=$ISNFT" >&2; exit 1; }
[ "$SEIZEPAUSED" = "false" ] || { echo "ABORT: seizeGuardianPaused=$SEIZEPAUSED" >&2; exit 1; }
[ "$VICTIM_CETH" -gt 0 ] 2>/dev/null || { echo "ABORT: victim cETH balance is $VICTIM_CETH" >&2; exit 1; }

SEIZED=$((VICTIM_CETH * 95 / 100))
CLAIM_WEI="$(python3 - "$SEIZED" "$ER" <<'PY'
import sys
seized=int(sys.argv[1]); er=int(sys.argv[2])
print(seized*er//10**18)
PY
)"
BORROW_USDT="${EX71_BORROW_USDT:-0}"
if ! [[ "$BORROW_USDT" =~ ^[0-9]+$ ]] || [ "$BORROW_USDT" -gt 1000000 ]; then
  echo "ABORT: EX71_BORROW_USDT must be 0..1000000 (D1-USDT cash cap 1 USDT)" >&2; exit 1
fi
if [ "$BORROW_USDT" -gt "$USDT_CASH" ]; then
  echo "ABORT: EX71_BORROW_USDT=$BORROW_USDT exceeds D1-USDT cash $USDT_CASH" >&2; exit 1
fi

BLOCK="$(cast block-number --rpc-url "$RPC_URL")"
GAS_PRICE="$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null | awk '{print $1}')"
python3 - "$SEIZED" "$CLAIM_WEI" "$CASH" "$USDT_CASH" "$BORROW_USDT" "$GAS_PRICE" "$BLOCK" <<'PY'
import sys
seized=int(sys.argv[1]); claim=int(sys.argv[2]); cash=int(sys.argv[3]); usdtcash=int(sys.argv[4])
borrow=int(sys.argv[5]); gp=int(sys.argv[6]); block=int(sys.argv[7])
claim_eth=claim/1e18; eth_price=1479.43141913; usdt_price=0.9988
gas_est=2405097
gas_wei=gas_est*gp
gas_usd=gas_wei/1e18*eth_price
gross_usd=borrow/1e6*usdt_price
net_now=gross_usd-gas_usd if borrow>0 else -gas_usd
print(f"EX71 preflight: block={block} expected_seized_cETH={seized}")
print(f"EX71 preflight: D1-ETH cash_wei={cash} seized_claim_wei={claim} claim_ETH={claim_eth:.18f} ($ {claim_eth*eth_price:.2f})")
print(f"EX71 preflight: D1-USDT cash_units={usdtcash} borrow_units={borrow}")
print(f"EX71 preflight: gas_price_wei={gp} gas_est={gas_est} gas_cost_usd={gas_usd:.4f}")
print(f"EX71 preflight: gross_liquid_usd={gross_usd:.4f} expected_net_now_usd={net_now:.4f} (NO-GO if <5)")
PY
echo "EX71 preflight: chain_id=1 block=$BLOCK proxy/impl/comptroller/D1-ETH/D1-USDC codehashes OK"
echo "EX71 preflight: VICTIM cETH=$VICTIM_CETH D1-ETH cash=$CASH wei seized_claim=$CLAIM_WEI wei"
echo "EX71 preflight: D1-USDT cash=$USDT_CASH units EX71_BORROW_USDT=$BORROW_USDT"

if [ "$FORK_SIM" = "1" ]; then
  echo "EX71 fork simulation (no broadcast): Ex71ForkTest at FORK_BLOCK=${FORK_BLOCK:-26682631}"
  FORK_URL="${FORK_URL:-$RPC_URL}" FORK_BLOCK="${FORK_BLOCK:-26682631}" \
    forge test --match-contract Ex71ForkTest -vv
  exit $?
fi

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "EX71 DRY-RUN: forge script simulation without --broadcast (stage=$STAGE)"
    EX71_PREFLIGHT_ONLY=0 EX71_STAGE="$STAGE" EX71_BORROW_USDT="$BORROW_USDT" \
      forge script script/Ex71Drops.s.sol:Ex71Drops --rpc-url "$RPC_URL" -vvvv
  else
    echo "EX71 DRY-RUN: PRIVATE_KEY unset -> read-only preflight-only forge script (no signing)"
    EX71_PREFLIGHT_ONLY=1 EX71_STAGE="$STAGE" EX71_BORROW_USDT="$BORROW_USDT" \
      forge script script/Ex71Drops.s.sol:Ex71Drops --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi

# ---- broadcast mode ----
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX71" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX71" >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never store it in a file)}"
if [ "$STAGE" = "drain" ] && [ "$CASH" -lt "$CLAIM_WEI" ] && [ "${EX71_ALLOW_NO_GO:-}" != "YES_I_UNDERSTAND_NO_GO" ]; then
  echo "ABORT: NO-GO guard - D1-ETH cash ($CASH wei) < seized claim ($CLAIM_WEI wei); seized cETH is illiquid until a third-party cash inflow. Set EX71_ALLOW_NO_GO=YES_I_UNDERSTAND_NO_GO to override (NOT RECOMMENDED)." >&2
  exit 1
fi
if [ "$STAGE" = "redeem" ]; then
  : "${EX71_RUNNER:?ABORT: set EX71_RUNNER to the deployed DropsAttackRunner address}"
  if [ "$CASH" -lt "$CLAIM_WEI" ]; then
    echo "ABORT: D1-ETH cash ($CASH wei) < seized claim ($CLAIM_WEI wei); redeem would revert with TOKEN_INSUFFICIENT_CASH" >&2; exit 1
  fi
fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" 2>/dev/null | awk '{print $1}')"
python3 - "$BAL" <<'PY' || exit 1
import sys
bal=int(sys.argv[1])
if bal <= 10**15:
    raise SystemExit(f"ABORT: sender ETH balance {bal} wei <= 0.001 ETH gas cushion")
PY
echo "BROADCAST ENABLED: chain=1 sender=$SENDER stage=$STAGE; submitting privately via RPC_URL (use Flashbots Protect/MEV Blocker)"
if [ "$STAGE" = "drain" ]; then
  EX71_PREFLIGHT_ONLY=0 EX71_STAGE="$STAGE" EX71_BORROW_USDT="$BORROW_USDT" \
    forge script script/Ex71Drops.s.sol:Ex71Drops --rpc-url "$RPC_URL" --broadcast --slow -vvvv
else
  EX71_PREFLIGHT_ONLY=0 EX71_STAGE="$STAGE" EX71_BORROW_USDT="$BORROW_USDT" EX71_RUNNER="${EX71_RUNNER:-}" EX71_REPAY_USDT="${EX71_REPAY_USDT:-0}" \
    forge script script/Ex71Drops.s.sol:Ex71Drops --rpc-url "$RPC_URL" --broadcast --slow -vvvv
fi
