#!/usr/bin/env bash
# EX-181 SageBet Market._fillOrdersShares conditional-fill drain (Arbitrum One, chainId 42161)
# VERDICT: NO-GO. Bug is real and fork-proven, gross drain $1.823602; net after gas/exit/bridge ~$1.64 < $5.
# Default: preflight + fork-proof dry-run (no broadcast, no key needed).
# Broadcast requires BOTH --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX181.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "${1:-}" != "" ] && [ "${1:-}" != "--broadcast" ]; then echo "usage: $0 [--broadcast]"; exit 2; fi

: "${RPC_URL:?set RPC_URL (Arbitrum One chain id 42161 RPC; archive state for fork proof)}"
USDC_E=0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8
M0=0x7a67A8d70F3316F608519F5AAC3fAfd52e41BE7A
M1=0x5fddE22b3a6a5B15059f47844f04424D7d981915
M2=0x77da7f75A998c0Bba3dDe2507393cBAE9B56f20d
M3=0x6Cf33B87D9818a6135751646c553a8D5F59b13eF

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "42161" ] || { echo "ABORT: chain id $CHAIN_ID != 42161"; exit 1; }
LATEST=$(cast block-number --rpc-url "$RPC_URL")
GAS_PRICE=$(cast gas-price --rpc-url "$RPC_URL")
echo "PREFLIGHT chain=$CHAIN_ID latest_block=$LATEST gasPrice=$GAS_PRICE"
for pair in "M0:$M0:1749647" "M1:$M1:58372" "M2:$M2:56641" "M3:$M3:56223"; do
  name=${pair%%:*}; rest=${pair#*:}; addr=${rest%%:*}; expect=${rest##*:}
  active=$(cast call "$addr" 'isMarketActive()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')
  fee=$(cast call "$addr" 'fee()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')
  min=$(cast call "$addr" 'minAmount()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')
  bal=$(cast call "$USDC_E" 'balanceOf(address)(uint256)' "$addr" --rpc-url "$RPC_URL" | awk '{print $1}')
  echo "PREFLIGHT $name=$addr active=$active fee=$fee minAmount=$min usdc_e=$bal expected=$expect"
  [ "$active" = "true" ] || { echo "ABORT: $name inactive"; exit 1; }
  [ "$fee" = "15000" ] || { echo "ABORT: $name fee changed"; exit 1; }
  [ "$min" = "10000" ] || { echo "ABORT: $name minAmount changed"; exit 1; }
  [ "$bal" = "$expect" ] || { echo "ABORT: $name USDC.e balance $bal != $expect (state changed)"; exit 1; }
done

cat <<'WARN'
WARNING (NO-GO): The conditional-share payout bug is real and fork-proven; draining M0-M3 yields
1,823,602 raw USDC.e ($1.823602). After gas, USDC.e->USDC swap, Across fee and funding the net is ~$1.64,
below the campaign's $5 GO floor. Do not broadcast for profit; package is reproducible/auditable only.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX181" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX181"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never echo or store)}"
  : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL (trusted/private Arbitrum RPC for broadcast)}"
  echo "BROADCASTING from env PRIVATE_KEY via trusted RPC (Arbitrum One has no public pending-tx mempool; sequencer ordering). Expected net ~+$1.64, below $5 GO threshold."
  forge script script/Exploit.s.sol:Exploit --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no broadcast, no key): fork proof at block ${FORK_BLOCK:-536389736}"
  forge test --match-path test/FreshPinProof.t.sol -vv
fi
