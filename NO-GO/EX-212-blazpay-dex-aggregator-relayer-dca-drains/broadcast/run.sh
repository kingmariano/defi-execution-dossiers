#!/usr/bin/env bash
# EX-212 Blazpay legacy relayer V0 sweep guard.
# VERDICT: NO-GO economically (all-in ETH-treasury net ~$4.91 < $5; Arbitrum DCA sibling already drained).
# Default: preflight + dry-run simulation (NO broadcast, NO signing, key optional).
# Broadcast requires BOTH --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212 plus PRIVATE_KEY in env.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then
  MODE="broadcast"
elif [ "${1:-}" != "" ]; then
  echo "usage: $0 [--broadcast]" >&2
  exit 2
fi

TARGET_CHAIN="${TARGET_CHAIN:-base}"
case "$TARGET_CHAIN" in
  base)
    EXPECTED_CHAIN=8453
    EXPECTED_IMPL=61afa4d0ff8aaaa1139351795ded57c67bc036ad
    SCRIPT="script/DrainBase.s.sol:DrainBase"
    TOKENS=(
      "USDBC:0xd9aAEc86B65D86f6A7B5B1b0c42FFA531710b6CA"
      "DAI:0x50c5725949A6F0c72E6C4a641F24049A917DB0Cb"
      "WETH:0x4200000000000000000000000000000000000006"
      "BSHIB:0xfEA9DcDc9E23a9068bF557AD5b186675C61d33eA"
    )
    ;;
  linea)
    EXPECTED_CHAIN=59144
    EXPECTED_IMPL=6ce8ed27f5c4bef1a4b88b76bce1626fdc3ee1e8
    SCRIPT="script/DrainLinea.s.sol:DrainLinea"
    TOKENS=("USDC:0x176211869cA2b568f2A7D4EE941E073a821EE1ff")
    ;;
  *)
    echo "ABORT: TARGET_CHAIN must be base or linea"; exit 1;;
esac

: "${RPC_URL:?set RPC_URL to the target-chain (Base or Linea) JSON-RPC endpoint}"

RELAYER=0x10c112A6032dC97ec8854457FA3961D29dB2045A
IMPL_SLOT=0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "$EXPECTED_CHAIN" ] || { echo "ABORT: chain id $CHAIN_ID != $EXPECTED_CHAIN"; exit 1; }
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
CODE=$(cast code "$RELAYER" --rpc-url "$RPC_URL")
[ "${#CODE}" -gt 2 ] || { echo "ABORT: relayer has no code"; exit 1; }
IMPL_RAW=$(cast storage "$RELAYER" "$IMPL_SLOT" --rpc-url "$RPC_URL")
IMPL=${IMPL_RAW: -40}
[ "$IMPL" = "$EXPECTED_IMPL" ] || { echo "ABORT: implementation $IMPL != expected $EXPECTED_IMPL"; exit 1; }
PAUSED=$(cast call "$RELAYER" "paused()(bool)" --rpc-url "$RPC_URL")
[ "$PAUSED" = "false" ] || { echo "ABORT: relayer paused=$PAUSED"; exit 1; }
OWNER=$(cast call "$RELAYER" "owner()(address)" --rpc-url "$RPC_URL")

echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK relayer=$RELAYER impl=0x$IMPL owner=$OWNER paused=$PAUSED"
LIVE_BAL=0
for item in "${TOKENS[@]}"; do
  NAME=${item%%:*}; TOKEN=${item#*:}
  BAL=$(cast call "$TOKEN" "balanceOf(address)(uint256)" "$RELAYER" --rpc-url "$RPC_URL" | awk '{print $1}')
  echo "PREFLIGHT token=$NAME address=$TOKEN relayer_balance=$BAL"
  if [ "$BAL" != "0" ]; then LIVE_BAL=1; fi
done
[ "$LIVE_BAL" = "1" ] || { echo "ABORT: all target token balances are zero (already swept)"; exit 1; }

SENDER=""
if [ -n "${PRIVATE_KEY:-}" ]; then
  SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
  SENDER_ETH=$(cast balance "$SENDER" --rpc-url "$RPC_URL")
  echo "PREFLIGHT sender=$SENDER gas_balance_wei=$SENDER_ETH"
fi

cat <<'WARN'
WARNING (NO-GO): EX-212 all-in ETH-treasury net is ~$4.91 < $5 threshold.
Base-only local net is ~$4.97; Linea holds ~$0.0545 USDC (not economically repatriable).
Arbitrum DCA sibling holds 0 (publicly drained 2026-12-24 ~13:53 UTC).
This package is provided for reproducibility; broadcasting is a deliberate low-value action.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX212" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
  [ -n "$SENDER" ] || { echo "ABORT: sender derivation failed"; exit 1; }
  [ "${SENDER_ETH:-0}" -ge 20000000000000 ] || { echo "ABORT: sender needs >=0.00002 ETH on chain $CHAIN_ID for gas (has ${SENDER_ETH:-0} wei)"; exit 1; }
  BROADCAST_RPC_URL="${PRIVATE_RPC_URL:-$RPC_URL}"
  BCAST_CHAIN=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
  [ "$BCAST_CHAIN" = "$EXPECTED_CHAIN" ] || { echo "ABORT: broadcast RPC chain id $BCAST_CHAIN != $EXPECTED_CHAIN"; exit 1; }
  echo "BROADCASTING $SCRIPT from $SENDER via configured RPC (Base/Linea sequencer has no public p2p mempool; use own/private RPC)."
  forge script "$SCRIPT" --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no signing, no broadcast). Simulating on fork of $RPC_URL at latest:"
  forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
  echo "DRY-RUN complete: no transaction signed or broadcast."
fi
