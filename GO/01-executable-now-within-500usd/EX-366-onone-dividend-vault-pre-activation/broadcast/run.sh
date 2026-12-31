#!/usr/bin/env bash
# EX-366 OnOne legacy DividendVault zero-balance pre-activation exploit (Base mainnet, chain id 8453).
# Default: preflight + fork simulation (NO signing, NO broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX366,
# PRIVATE_KEY, PRIVATE_RPC_URL, and RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; elif [ -n "${1:-}" ]; then
  echo "usage: $0 [--broadcast]" >&2; exit 2
fi

: "${RPC_URL:?set RPC_URL to a Base mainnet read RPC}"

VAULT=0x7301AA3ED915BEBd446048bB775DeBE09aEE2f3B
ROUTER=0xA20e3737227c6c707B1CF5Bec879723c984470Ee
ESCROW=0xA254AA83FE36c35dBeE3B2f23b01d80128185b49
SINK=0x6AddacB7BFb9c3d6bA8212ba48a145BA448cC373
ZERO=0x0000000000000000000000000000000000000000
EXPECTED_VAULT_CODEHASH=0xdbb2a73dd43ccb3d15230efa7caa988c8b2f0217b6a51d01fbc3eb179a1d8946
EXPECTED_ROUTER_CODEHASH=0x03645fb8894ff78deebcaeaf37c45d86adcf55c18ee90692bb5bf0cd6c5ea5b8
SEED=4900000000000

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "8453" ] || { echo "ABORT: chain id $CHAIN_ID != 8453"; exit 1; }
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
CRED=$(cast call "$ESCROW" "credited(address,address)(uint256)" "$VAULT" "$ZERO" --rpc-url "$RPC_URL" | awk '{print $1}')
APS=$(cast call "$VAULT" "accPerShare()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
CIRC=$(cast call "$VAULT" "circulating()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
VETH=$(cast balance "$VAULT" --rpc-url "$RPC_URL")
SINKCRED=$(cast call "$ESCROW" "credited(address,address)(uint256)" "$SINK" "$ZERO" --rpc-url "$RPC_URL" | awk '{print $1}')
VHASH=$(cast keccak "$(cast code "$VAULT" --rpc-url "$RPC_URL")")
RHASH=$(cast keccak "$(cast code "$ROUTER" --rpc-url "$RPC_URL")")

echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK vault=$VAULT escrow_credited_wei=$CRED accPerShare=$APS circulating=$CIRC vault_eth_wei=$VETH sink_credited_wei=$SINKCRED"
echo "PREFLIGHT vault_codehash=$VHASH router_codehash=$RHASH"

[ "$VHASH" = "$EXPECTED_VAULT_CODEHASH" ] || { echo "ABORT: DividendVault codehash changed"; exit 1; }
[ "$RHASH" = "$EXPECTED_ROUTER_CODEHASH" ] || { echo "ABORT: router codehash changed"; exit 1; }
[ "$APS" = "0" ] || { echo "ABORT: accPerShare != 0 (someone already harvested; re-derive state)"; exit 1; }
[ "$VETH" = "0" ] || { echo "ABORT: vault already holds ETH (state changed)"; exit 1; }
[ "$CIRC" = "3087778771858359165212" ] || { echo "ABORT: circulating SPIKE changed ($CIRC)"; exit 1; }
[ "$CRED" -ge 4500000000000000 ] || { echo "ABORT: escrow pot $CRED < 0.0045 ETH"; exit 1; }

SENDER=""
if [ -n "${PRIVATE_KEY:-}" ]; then
  SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
  SBAL=$(cast balance "$SENDER" --rpc-url "$RPC_URL")
  echo "PREFLIGHT sender=$SENDER balance_wei=$SBAL"
fi

cat <<'WARN'
EX-366 GO (executable_within_budget): seed 0.0000049 ETH; expected net on Base ~$7.79 after Base gas/L1 fee
and ~$7.75 after Across Base->Ethereum repatriation (live quotes in ../evidence/bridge_quotes.json).
Private mempool: Base has no public pending-tx mempool (single sequencer). Use Merkle Base private RPC
https://base.merkle.io as PRIVATE_RPC_URL (or direct Base sequencer / bloXroute Base private tx);
never submit to a gossip mempool. Default dry-run performs no signing and no broadcast.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX366" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX366"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
  : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL to Merkle Base private RPC or direct Base sequencer RPC}"
  [ -n "$SENDER" ] || { echo "ABORT: sender derivation failed"; exit 1; }
  BCAST_CHAIN=$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")
  [ "$BCAST_CHAIN" = "8453" ] || { echo "ABORT: broadcast RPC chain id $BCAST_CHAIN != 8453"; exit 1; }
  [ "${SBAL:-0}" -ge 50000000000000 ] || { echo "ABORT: sender balance ${SBAL:-0} < 0.00005 ETH needed for seed+gas"; exit 1; }
  echo "BROADCASTING EX-366 from $SENDER via PRIVATE_RPC_URL (seed $SEED wei)"
  forge script script/Ex366.s.sol:Ex366Script --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no signing, no broadcast): fork simulation at pinned Base block 77072284."
  forge test --match-path test/Ex366Fork.t.sol -vv
  echo "DRY-RUN complete: no transaction signed or broadcast."
fi
