#!/usr/bin/env bash
# EX-271 — BOT Oracle stale-escrow exploit (BOT Chain, chain id 677).
# VERDICT: NO-GO (net ~0.0626 BOT ~ $0.21; finite 0.09 BOT escrow; bridge-out min 10 USDT).
# Default: DRY-RUN (preflight + fork test at pin 35483527; no signing, no broadcast).
# Broadcast requires BOTH --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271,
# PRIVATE_KEY, RPC_URL, and PHASE=phase1|withdraw. Uses only env vars; never prints keys.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; elif [ -n "${1:-}" ]; then
  echo "usage: $0 [--broadcast]" >&2; exit 2
fi
PHASE="${PHASE:-phase1}"
RPC_URL="${RPC_URL:-https://rpc.botchain.ai}"

COORD=0x9A39fc7A9385F820CC9820E291519762DA0720a3
OPS=0xfC059C84744843B1651bfa414D5500c0dF8Ca9D1

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "677" ] || { echo "ABORT: chain id $CHAIN_ID != 677"; exit 1; }
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
NEXT=$(cast call "$COORD" "nextRequestId()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
ACCRUED=$(cast call "$COORD" "accruedProtocolFees()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
CBAL=$(cast balance "$COORD" --rpc-url "$RPC_URL")
OPSBAL=$(cast balance "$OPS" --rpc-url "$RPC_URL")
MINSTAKE=$(cast call "$OPS" "minStake()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
UNBOND=$(cast call "$OPS" "unbondingPeriod()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
OPCOUNT=$(cast call "$OPS" "operatorCount()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
COORD_IMPL=$(cast storage "$COORD" 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc --rpc-url "$RPC_URL")
OPS_IMPL=$(cast storage "$OPS" 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc --rpc-url "$RPC_URL")

echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK phase=$PHASE"
echo "PREFLIGHT coord=$COORD ops=$OPS coordinator_balance=$CBAL ops_balance=$OPSBAL"
echo "PREFLIGHT nextRequestId=$NEXT accruedProtocolFees=$ACCRUED minStake=$MINSTAKE unbondingPeriod=$UNBOND operatorCount=$OPCOUNT"
echo "PREFLIGHT coord_impl_slot=$COORD_IMPL ops_impl_slot=$OPS_IMPL"

[ "$NEXT" = "147" ] || { echo "ABORT: nextRequestId=$NEXT != 147"; exit 1; }
[ "$MINSTAKE" = "100000000000000000" ] || { echo "ABORT: minStake=$MINSTAKE != 0.1 BOT"; exit 1; }
[ "$UNBOND" = "3600" ] || { echo "ABORT: unbondingPeriod=$UNBOND != 3600"; exit 1; }
[ "$ACCRUED" = "70600000000000000" ] || { echo "ABORT: accruedProtocolFees=$ACCRUED != 0.0706 BOT"; exit 1; }
[ "$CBAL" -ge 160600000000000000 ] || { echo "ABORT: coordinator balance $CBAL < 0.1606 BOT"; exit 1; }
[ "$OPSBAL" -ge 100000000000000000 ] || { echo "ABORT: operator registry balance $OPSBAL < 0.1 BOT"; exit 1; }
[[ "$COORD_IMPL" == *3b088943ad69b6fcf518f2159e274564b77ae879 ]] || { echo "ABORT: coordinator implementation slot changed ($COORD_IMPL)"; exit 1; }
[[ "$OPS_IMPL" == *8301ddd175abfead18a3a3755debfb5d52cc05d2 ]] || { echo "ABORT: operator implementation slot changed ($OPS_IMPL)"; exit 1; }

# Verify the five stale Pending requests 101..105 via cast at latest state.
for id in 101 102 103 104 105; do
  RAW=$(cast call "$COORD" "requests(uint256)(address,bytes32,bytes32,uint256,address,uint64,uint64,uint64,uint8,bytes32,address,address)" "$id" --rpc-url "$RPC_URL")
  STATUS=$(echo "$RAW" | sed -n '9p' | awk '{print $1}')
  [ "$STATUS" = "0" ] || { echo "ABORT: request $id status=$STATUS != Pending(0)"; exit 1; }
done
echo "PREFLIGHT stale_requests_101_105=Pending fees=5x0.018 BOT escrow=0.09 BOT"

if [ -n "${PRIVATE_KEY:-}" ]; then
  SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
  SBAL=$(cast balance "$SENDER" --rpc-url "$RPC_URL")
  echo "PREFLIGHT sender=$SENDER balance_wei=$SBAL"
fi

cat <<'WARN'
WARNING (NO-GO): This exploit captures 0.081 BOT (90% of 0.09 BOT stale escrow) = $0.2740 gross
at $3.38283/BOT. All-in EOA gas 8 tx est 1,106,250 gas x 20 gwei = 0.022125 BOT ($0.0748) leaves
~0.058875 BOT (~$0.199 local net; BDEX 0.081 WBOT->USDT quote 0.282056 USDT, net ~$0.207). Official
BOT Chain bridge requires >10 USDT outbound with min 1 USDT fee; profit cannot be repatriated to
ETH treasury (net $0). Finite one-shot escrow, nextRequestId=147 unchanged 2.08d. Do NOT broadcast.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX271" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
  [ -n "${SENDER:-}" ] || { echo "ABORT: sender derivation failed"; exit 1; }
  echo "BROADCAST PHASE=$PHASE from $SENDER via $RPC_URL"
  PHASE="$PHASE" forge script script/Ex271Exploit.s.sol:Ex271Exploit --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no signing, no broadcast): fork test at pinned BOT block 35483527."
  forge test --match-path test/Ex271Fork.t.sol -vv
  echo "DRY-RUN complete: no transaction signed or broadcast."
fi
