#!/usr/bin/env bash
# EX-218 guarded launcher. Default = dry-run simulation. NO-GO dust package.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi
: "${RPC_URL:?set RPC_URL to target-chain mainnet RPC}"
TARGET="${TARGET:-sei_wsei}"
RECIPIENT="${RECIPIENT:?set RECIPIENT to your receiving address}"
case "$TARGET" in
  sei_wsei) EXPECTED_CHAIN=1329; ROUTER=0x300b3D30aaBf46b05983284f0297D966E92bbeB2; SHORTCUTS=0xE532C864B7eD73B5188B8410AD2Acd4a7ed7BA26; TOKEN=0xE30feDd158A2e3b13e9badaeABaFc5516e95e8C7; PIN=250636443; ROUTER_HASH=; SHORTCUTS_HASH= ;;
  monad_wmon) EXPECTED_CHAIN=143; ROUTER=0xCfBAa9Cfce952Ca4F4069874fF1Df8c05e37a3c7; SHORTCUTS=0x0d14f7c957bd15f5Bec423F9b1B51E122D90Fc76; TOKEN=0x3bd359C1119dA7Da1D913D1C4D2B7c461115433A; PIN=133678149; ROUTER_HASH=; SHORTCUTS_HASH= ;;
  gnosis_weth) EXPECTED_CHAIN=100; ROUTER=0xF75584eF6673aD213a685a1B58Cc0330B8eA22Cf; SHORTCUTS=0x4Fe93ebC4Ce6Ae4f81601cC7Ce7139023919E003; TOKEN=0x6A023CCd1ff6F2045C3309768eAd9E68F978f6e1; PIN=49958819; ROUTER_HASH=; SHORTCUTS_HASH= ;;
  op_weeth) EXPECTED_CHAIN=10; ROUTER=0xF75584eF6673aD213a685a1B58Cc0330B8eA22Cf; SHORTCUTS=0x4Fe93ebC4Ce6Ae4f81601cC7Ce7139023919E003; TOKEN=0x5A7fACB970D094B6C7FF1df0eA68D99E6e73CBFF; PIN=161272069; ROUTER_HASH=; SHORTCUTS_HASH= ;;
  op_wsteth) EXPECTED_CHAIN=10; ROUTER=0x80EbA3855878739F4710233A8a19d89Bdd2ffB8E; SHORTCUTS=0x7d585B0e27BBb3D981b7757115EC11F47c476994; TOKEN=0x1F32b1c2345538c0c6f582fCB022739c4A194Ebb; PIN=161272069; ROUTER_HASH=; SHORTCUTS_HASH= ;;
  op_op) EXPECTED_CHAIN=10; ROUTER=0x80EbA3855878739F4710233A8a19d89Bdd2ffB8E; SHORTCUTS=0x7d585B0e27BBb3D981b7757115EC11F47c476994; TOKEN=0x4200000000000000000000000000000000000042; PIN=161272069; ROUTER_HASH=; SHORTCUTS_HASH= ;;
  bsc_btcb) EXPECTED_CHAIN=56; ROUTER=0xF75584eF6673aD213a685a1B58Cc0330B8eA22Cf; SHORTCUTS=0x4Fe93ebC4Ce6Ae4f81601cC7Ce7139023919E003; TOKEN=0x7130d2A12B9BCbFAe4f2634d864A1Ee1Ce3Ead9c; PIN=141281265; ROUTER_HASH=; SHORTCUTS_HASH= ;;
  *) echo "ABORT: unknown TARGET=$TARGET" >&2; exit 2;;
esac
chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "$EXPECTED_CHAIN" ]]; then echo "ABORT: chain id $chain_id != $EXPECTED_CHAIN" >&2; exit 1; fi
latest=$(cast block-number --rpc-url "$RPC_URL")
bal=$(cast call "$TOKEN" "balanceOf(address)(uint256)" "$SHORTCUTS" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$bal" == "0" ]]; then echo "ABORT: residual balance is zero (already swept)"; exit 1; fi
echo "EX-218 preflight target=$TARGET chain=$chain_id latest_block=$latest pin=$PIN router=$ROUTER shortcuts=$SHORTCUTS token=$TOKEN live_balance_raw=$bal"
echo "WARNING: NO-GO package — total optimized gross ~\$0.53 across all chains (<\$5); sweep is one-shot dust, no principal required."
if [[ "$MODE" == "--dry-run" ]]; then
  echo "mode=DRY_RUN (no key, no broadcast); simulating fork call..."
  DRY_RUN=1 TARGET="$TARGET" RPC_URL="$RPC_URL" RECIPIENT="$RECIPIENT" forge script script/EX218Sweep.s.sol:EX218Sweep --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete; no transaction broadcast."
  exit 0
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY env for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX218" ]]; then echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX218" >&2; exit 1; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_ACCEPT_SUB5_DUST_PROFIT" ]]; then echo "ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_DUST_PROFIT to proceed anyway" >&2; exit 1; fi
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
bchain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bchain" != "$EXPECTED_CHAIN" ]]; then echo "ABORT: broadcast RPC chain $bchain != $EXPECTED_CHAIN" >&2; exit 1; fi
DRY_RUN=0 TARGET="$TARGET" RPC_URL="$RPC_URL" RECIPIENT="$RECIPIENT" forge script script/EX218Sweep.s.sol:EX218Sweep --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
echo "Broadcast submitted for $TARGET. Verify balance at shortcuts is 0 and recipient received tokens."
