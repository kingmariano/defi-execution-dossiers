#!/usr/bin/env bash
# EX-255 Phoenix Finance Wanchain guarded runner.
# Default = DRY-RUN fork test (no key, no broadcast).
# Live broadcast requires --broadcast + CONFIRM_BROADCAST=YES_EX255_NO_GO + PRIVATE_KEY env.
# Verdict NO-GO: all-in ETH-treasury net ~$2.21 < $5; WanBridge retires as early as 2026-12-31.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --broadcast) MODE="broadcast"; shift ;;
    --dry-run) MODE="dry-run"; shift ;;
    *) echo "ABORT: unknown arg $1" >&2; exit 2 ;;
  esac
done

RPC_URL="${RPC_URL:-https://gwan-ssl.wandevs.org:56891}"
export RPC_URL
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "888" ]] || { echo "ABORT: chain id $CHAIN_ID != 888 (Wanchain)" >&2; exit 2; }

POOL=0xF6A75197613193bc338A18B28dA3B2cC6dfFAC9A
IMPL=0x6aC13e0D9f354aC64ff4A2c2F8a419F5fc66F253
STAKEPOOL=0xb9B07131c806435F72250A4Ed6FB2DCE912b9Ec4
USDT=0x11e77E27Af5539872efEd10abaA0b408cfd9fBBD

POOL_CODE="$(cast code "$POOL" --rpc-url "$RPC_URL")"
POOL_SIZE=$(( (${#POOL_CODE} - 2) / 2 ))
[[ "$POOL_SIZE" == "3111" ]] || { echo "ABORT: pool proxy code size $POOL_SIZE != 3111" >&2; exit 2; }
GOT_IMPL="$(cast call "$POOL" 'implementation()(address)' --rpc-url "$RPC_URL" | head -1 | tr -d '\n')"
[[ "${GOT_IMPL,,}" == "${IMPL,,}" ]] || { echo "ABORT: implementation $GOT_IMPL != $IMPL" >&2; exit 2; }
VER="$(cast call "$POOL" 'version()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$VER" == "7" ]] || { echo "ABORT: proxy version $VER != 7" >&2; exit 2; }
XRP_BAL="$(cast call "$STAKEPOOL" 'poolBalance()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$XRP_BAL" == "4000000" ]] || { echo "ABORT: XRP stakePool poolBalance $XRP_BAL != 4000000 raw" >&2; exit 2; }
POOL_USDT="$(cast call "$USDT" 'balanceOf(address)(uint256)' "$POOL" --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$POOL_USDT" == "3" ]] || { echo "ABORT: pool residual USDT $POOL_USDT != 3 raw" >&2; exit 2; }
GP="$(cast gas-price --rpc-url "$RPC_URL")"
echo "Preflight OK: chain=888 pool=$POOL impl=$IMPL v=7 size=$POOL_SIZE XRP_stake=4000000 poolUSDT=3 gasPriceWei=$GP"

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_EX255_NO_GO" ]] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_EX255_NO_GO" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: broadcast requires PRIVATE_KEY env var (never stored in files)" >&2; exit 2; }
  SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
  USDT_BAL="$(cast call "$USDT" 'balanceOf(address)(uint256)' "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
  WAN_BAL="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
  python3 -c "import sys; sys.exit(0 if int(sys.argv[1]) >= 1623249 else 1)" "$USDT_BAL" || { echo "ABORT: sender USDT $USDT_BAL < 1623249 raw attack capital (1.623249 USDT)" >&2; exit 2; }
  python3 -c "import sys; sys.exit(0 if int(sys.argv[1]) >= 100000000000000000 else 1)" "$WAN_BAL" || { echo "ABORT: sender WAN $WAN_BAL < 0.1 WAN gas" >&2; exit 2; }
  echo "LIVE BROADCAST MODE (NO-GO reproduction): chain=888 sender=$SENDER usdtRaw=$USDT_BAL wanWei=$WAN_BAL"
  forge script script/PhoenixWanExecute.s.sol:PhoenixWanExecute --rpc-url "$RPC_URL" --broadcast --slow -vv
else
  echo "DRY-RUN mode: fork test at block 47970077; no key, no tx sent."
  forge test --fork-url "$RPC_URL" --fork-block-number 47970077 --match-path test/ForkDryRun.t.sol -vv
  echo "DRY-RUN complete. No transaction was signed or broadcast."
fi
