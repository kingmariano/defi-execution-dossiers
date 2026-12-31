#!/usr/bin/env bash
# EX-240 Swing Polygon legacy Switch sweep - guarded launcher (chain id 137)
# Default = DRY-RUN simulation. No broadcast without --broadcast + CONFIRM_BROADCAST=YES.
# NO-GO: max on-chain net ~$0.05 after gas (1 MATIC residual, one-time), <$5 threshold.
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

[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (Polygon chain id 137 RPC; not stored in files)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "137" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 137 (Polygon PoS)" >&2; exit 2; }

SWITCH=0xf663f00147b03487f94fD4a3DC4E76Fb6B2C7D85
ETH_SENTINEL=0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE
USDC_E=0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174
BAL="$(cast balance "$SWITCH" --rpc-url "$RPC_URL")"
[[ "$BAL" =~ ^[0-9]+$ ]] && python3 -c "import sys; sys.exit(0 if int(sys.argv[1]) > 0 else 1)" "$BAL" || { echo "ABORT: target native balance $BAL is zero (already swept)" >&2; exit 2; }
QUOTE="$(cast call "$SWITCH" 'getExpectedReturn(address,address,uint256,uint256,uint256)(uint256,uint256[])' "$ETH_SENTINEL" "$USDC_E" "$BAL" 1 0 --rpc-url "$RPC_URL" | head -1 | awk '{print $1}')"
[[ "$QUOTE" =~ ^[0-9]+$ ]] && python3 -c "import sys; sys.exit(0 if int(sys.argv[1]) > 0 else 1)" "$QUOTE" || { echo "ABORT: zero quote" >&2; exit 2; }
GASPRICE="$(cast gas-price --rpc-url "$RPC_URL")"
echo "Preflight OK: chain=137 target_balance_wei=$BAL quote_usdc6=$QUOTE gasPriceWei=$GASPRICE"
echo "NOTE: 1 MATIC -> ~$QUOTE micro-USDC (~0.054 USDC); net after gas ~$0.050, below \$5 GO threshold; one-time sweep."

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: broadcast requires PRIVATE_KEY env var (never stored in files)" >&2; exit 2; }
  SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
  SBAL="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
  echo "LIVE BROADCAST MODE: chain=137 sender=$SENDER balanceWei=$SBAL (no keys printed)"
  if ! python3 -c "import sys; sys.exit(0 if int(sys.argv[1]) >= 6*10**16 else 1)" "$SBAL"; then echo "ABORT: sender needs >=0.06 MATIC for gas (conservative estimate 264,850 gas @ 275 gwei = 0.0728 MATIC)" >&2; exit 2; fi
  EXECUTION_DRY_RUN=false forge script script/EX240Sweep.s.sol:EX240Sweep --rpc-url "$RPC_URL" --broadcast -vvvv
else
  SENDER="${SENDER_ADDRESS:-0x000000000000000000000000000000000000bEEF}"
  echo "DRY-RUN MODE: simulating from $SENDER with local cheat-funded MATIC; no broadcast."
  SENDER_ADDRESS="$SENDER" EXECUTION_DRY_RUN=true forge script script/EX240Sweep.s.sol:EX240Sweep --rpc-url "$RPC_URL" --sender "$SENDER" --skip-simulation -vvvv
fi
