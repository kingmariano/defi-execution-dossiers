#!/usr/bin/env bash
# EX-234 guarded launcher. Default = dry-run simulation. NO-GO dust package.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2; fi
: "${RPC_URL:?set RPC_URL to Arbitrum One mainnet RPC (chain id 42161)}"
RECIPIENT="${RECIPIENT:?set RECIPIENT to your receiving address (0x...)}"

CORE=0xAA135b6EB5943B6EB9a6C0d2b4d9184454159670
EXEC=0x3C6A4e49Ef7584033A0956eac0e5DE3feEDf69E0
MODULE=0x8571eb9b18201dFA3e48fFc5c37B61b52f63A975
FUSDC=0x4CFA50B7Ce747e2D61724fcAc57f24B748FF2b2A
EXPECTED_CORE=0x05c5599649521bfe7511106c67d257af604005cd21cc491c3ad5a353fc2eff28
EXPECTED_EXEC=0x72e40ac860f3450cff92f516daf596b11b28eb855a0e99313bfde29361a3102a
EXPECTED_MODULE=0xe6196cf0bdccb3a5fbe28f8decd352fc2ede57133c3cf638d6391eaab523fcbc

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "42161" ]]; then echo "ABORT: chain id $chain_id != 42161 (Arbitrum One)" >&2; exit 1; fi
latest=$(cast block-number --rpc-url "$RPC_URL")
for pair in "core:$CORE:$EXPECTED_CORE" "executioner:$EXEC:$EXPECTED_EXEC" "module:$MODULE:$EXPECTED_MODULE"; do
  name=${pair%%:*}; rest=${pair#*:}; addr=${rest%%:*}; want=${rest#*:}
  got=$(cast keccak "$(cast code "$addr" --rpc-url "$RPC_URL")")
  if [[ "$got" != "$want" ]]; then echo "ABORT: $name codehash $got != $want" >&2; exit 1; fi
done
fusdc_bal=$(cast call "$FUSDC" "balanceOf(address)(uint256)" "$EXEC" --rpc-url "$RPC_URL" | awk '{print $1}')
eth_bal=$(cast balance "$RECIPIENT" --rpc-url "$RPC_URL")
echo "EX-234 preflight chain=$chain_id block=$latest core=$CORE exec=$EXEC module=$MODULE exec_fUSDC_raw=$fusdc_bal recipient_ETH_wei=$eth_bal"
if [[ "$fusdc_bal" == "0" ]]; then echo "ABORT: Executioner fUSDC balance is already 0 (nothing to sweep)" >&2; exit 1; fi
echo "WARNING: NO-GO dust package — gross exit ceiling ~\$0.0234, gas ~\$0.039 => NET NEGATIVE ~-\$0.015; do not broadcast."

if [[ "$MODE" == "--dry-run" ]]; then
  echo "mode=DRY_RUN (no key, no broadcast); simulating on fork..."
  DRY_RUN=1 RPC_URL="$RPC_URL" RECIPIENT="$RECIPIENT" forge script script/EX234Drain.s.sol:EX234Drain --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete; no transaction broadcast. Compare with fork test: forge test --fork-url \$RPC_URL --fork-block-number 537905263 -vv"
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY env for --broadcast (never pass on command line or commit)}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX234" ]]; then echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX234" >&2; exit 1; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_ACCEPT_SUB5_NEGATIVE_NET" ]]; then echo "ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_NEGATIVE_NET to proceed" >&2; exit 1; fi
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
bchain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bchain" != "42161" ]]; then echo "ABORT: broadcast RPC chain $bchain != 42161" >&2; exit 1; fi
DRY_RUN=0 RPC_URL="$RPC_URL" RECIPIENT="$RECIPIENT" forge script script/EX234Drain.s.sol:EX234Drain --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
echo "Broadcast submitted. Verify EXEC fUSDC balance == 0 and RECIPIENT received 91328 raw fUSDC. Exit: swap fUSDC->USDC via Uniswap V3 fee=500 pool 0x6D6E11ee57b784AB0B0E5738AD142016d0aC083a (~0.023399 USDC), NOT Fluid erc20Out (reverts)."
