#!/usr/bin/env bash
# EX-213 CherumFanOutRouter claimStuckFunds guard (Polygon PoS, chain id 137).
# VERDICT: NO-GO economically (local net ~$0.023; ETH-treasury net $0; < $5 threshold).
# Default: preflight + fork-test simulation (NO signing, NO broadcast).
# Broadcast requires BOTH --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213,
# PRIVATE_KEY, and PRIVATE_RPC_URL (Polygon private mempool/private-tx endpoint).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; else
  if [ "${1:-}" != "" ]; then echo "usage: $0 [--broadcast]" >&2; exit 2; fi
fi
STEP="${STEP:-open}"
: "${RPC_URL:?set RPC_URL to Polygon PoS read RPC}"

FANOUT=0x925A2EdA850f786fc40BEF6AFb42c2B36631d391
USDC=0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359
PERMIT2=0x000000000022D473030F116dDEE9F6B43aC78BA3
RELAY_PROXY=0xCcC88a9d1B4ED6b0EABA998850414b24f1c315bE
EXPECTED_OWNER=0x3271Bd563cD39cAa67EC8944f2Dc7e67a81543B0

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "137" ] || { echo "ABORT: chain id $CHAIN_ID != 137"; exit 1; }
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
OWNER=$(cast call "$FANOUT" "owner()(address)" --rpc-url "$RPC_URL")
PAUSED=$(cast call "$FANOUT" "paused()(bool)" --rpc-url "$RPC_URL")
MAXLEGS=$(cast call "$FANOUT" "maxBatchLegs()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
RELAYER_ENABLED=$(cast call "$FANOUT" "relayerEnabled()(bool)" --rpc-url "$RPC_URL")
RESERVED=$(cast call "$FANOUT" "refundReserved(address)(uint256)" "$USDC" --rpc-url "$RPC_URL" | awk '{print $1}')
STRAY=$(cast call "$USDC" "balanceOf(address)(uint256)" "$FANOUT" --rpc-url "$RPC_URL" | awk '{print $1}')
ALLOWED_TARGET=$(cast call "$FANOUT" "allowedTarget(address)(bool)" "$RELAY_PROXY" --rpc-url "$RPC_URL")
ALLOWED_SEL=$(cast call "$FANOUT" "allowedSelector(address,bytes4)(bool)" "$RELAY_PROXY" 0xf9e4bab4 --rpc-url "$RPC_URL")
KILLED=$(cast call "$FANOUT" "bridgeKilled(address)(bool)" "$RELAY_PROXY" --rpc-url "$RPC_URL")
RELAY_CODE=$(cast code "$RELAY_PROXY" --rpc-url "$RPC_URL")
RELAY_CODE_LEN=$(( (${#RELAY_CODE} - 2) / 2 ))
CODE=$(cast code "$FANOUT" --rpc-url "$RPC_URL")
FANOUT_HASH=$(cast keccak "$CODE")

echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK step=$STEP fanout=$FANOUT owner=$OWNER paused=$PAUSED maxBatchLegs=$MAXLEGS relayerEnabled=$RELAYER_ENABLED"
echo "PREFLIGHT usdc_stray=$STRAY refundReserved=$RESERVED allowedTargetRelay=$ALLOWED_TARGET allowedSelector_f9e4bab4=$ALLOWED_SEL bridgeKilled=$KILLED relayCodeBytes=$RELAY_CODE_LEN"
echo "PREFLIGHT fanout_runtime_hash=$FANOUT_HASH"

[ "$OWNER" = "$EXPECTED_OWNER" ] || { echo "ABORT: owner changed ($OWNER)"; exit 1; }
[ "$PAUSED" = "false" ] || { echo "ABORT: router paused"; exit 1; }
[ "$MAXLEGS" = "12" ] || { echo "ABORT: maxBatchLegs=$MAXLEGS != 12"; exit 1; }
[ "$RELAYER_ENABLED" = "false" ] || { echo "ABORT: relayerEnabled changed"; exit 1; }
[ "$STRAY" -ge 30000 ] || { echo "ABORT: stray USDC $STRAY < 30000 raw"; exit 1; }
[ "$RESERVED" -ge 30000 ] || { echo "ABORT: refundReserved $RESERVED < 30000 raw"; exit 1; }
[ "$ALLOWED_TARGET" = "true" ] || { echo "ABORT: RelayApprovalProxyV3 not allowed"; exit 1; }
[ "$ALLOWED_SEL" = "true" ] || { echo "ABORT: selector 0xf9e4bab4 not allowed"; exit 1; }
[ "$KILLED" = "false" ] || { echo "ABORT: RelayApprovalProxyV3 killed"; exit 1; }
[ "$RELAY_CODE_LEN" -gt 0 ] || { echo "ABORT: relay proxy has no code"; exit 1; }
[ "$FANOUT_HASH" = "0x8710a9ec90bb352dd0bb259b3ea56de9762ccfe943d9bf5dcbc6262c2650120c" ] || { echo "ABORT: fanout codehash changed"; exit 1; }

SENDER=""
if [ -n "${PRIVATE_KEY:-}" ]; then
  SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
  SENDER_USDC=$(cast call "$USDC" "balanceOf(address)(uint256)" "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')
  SENDER_POL=$(cast balance "$SENDER" --rpc-url "$RPC_URL")
  echo "PREFLIGHT sender=$SENDER usdc=$SENDER_USDC pol_wei=$SENDER_POL"
fi

cat <<'WARN'
WARNING (NO-GO): EX-213 gross is 30,000 raw USDC = $0.03. Local net after ~$0.0068 gas is ~$0.0232;
max local exit-to-POL net ~$0.0209; ETH-treasury repatriation is uneconomic (Across AMOUNT_TOO_LOW
at 0.03 USDC; 1 USDC quote fee 29,835 raw; min ~0.50 USDC), so treasury net = $0.00.
Sequential two-phase path: STEP=open now, wait > 1 hour past the stored deadline, then STEP=claim.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX213" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
  : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL to Polygon Private Mempool or private-tx RPC}"
  : "${PERMIT2_NONCE:=0}"
  [ -n "$SENDER" ] || { echo "ABORT: sender derivation failed"; exit 1; }
  [ "${SENDER_USDC:-0}" -ge 30000 ] || { echo "ABORT: sender USDC ${SENDER_USDC:-0} < 30000 raw (0.03 USDC)"; exit 1; }
  [ "${SENDER_POL:-0}" -ge 150000000000000000 ] || { echo "ABORT: sender POL < 0.15 POL for gas (has ${SENDER_POL:-0} wei)"; exit 1; }
  BCAST_CHAIN=$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")
  [ "$BCAST_CHAIN" = "137" ] || { echo "ABORT: broadcast RPC chain id $BCAST_CHAIN != 137"; exit 1; }
  echo "BROADCASTING STEP=$STEP from $SENDER via PRIVATE_RPC_URL"
  STEP="$STEP" PERMIT2_NONCE="$PERMIT2_NONCE" forge script script/Cherum.s.sol:Cherum --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no signing, no broadcast): running fork simulation at pinned Polygon block 99625185."
  forge test --match-path test/Ex213Fork.t.sol -vv
  echo "DRY-RUN complete: no transaction signed or broadcast."
fi
