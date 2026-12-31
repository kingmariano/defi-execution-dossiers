#!/usr/bin/env bash
# EX-399 — ENS mainnet Graveyard stale ENSv1 resolver (Ethereum chain id 1).
# VERDICT: NO-GO (no protocol-held funds; requires victim legacy ENSv1 payer after reservation lapse;
# realizable extraction now $0).
# Default mode: preflight + fork-test simulation (NO signing, NO broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399,
# PRIVATE_KEY, PRIVATE_RPC_URL (Ethereum private relay e.g. MEV Blocker / Flashbots Protect), NAME_LABEL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; else
  if [ "${1:-}" != "" ]; then echo "usage: $0 [--broadcast]" >&2; exit 2; fi
fi
STEP="${STEP:-setup}"
: "${RPC_URL:?set RPC_URL to Ethereum mainnet read RPC}"

ENS=0x00000000000C2E074eC69A0dFb2997BA6C7d2e1e
GRAVEYARD=0xDa021A2C1C2F99574D861Ef8c6fA745851BEB7F6
BASE=0x57f1887a8BF19b14fC0dF6Fd9B2acc9Af147eA85
ETH_REGISTRY=0xf60aba43E1f7F3DAB1186Ff03B561401C9Df85E2
GRAVEYARD_HASH=0x297caf9299a47b9b18936a7770fe3152de15ee0eccf445ebc32e515e907c3b93
ENS_HASH=0xd6bfd5d6f1384a1f6ea57b8a8412de5552f138d42021cf7c4941e33206f529e4
BASE_HASH=0x15557327bea19f454db3ec207da1a440b6d9318af56e52e2a3eba440d4b62e0a

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "1" ] || { echo "ABORT: chain id $CHAIN_ID != 1"; exit 1; }
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
GRAVEYARD_RUNTIME_HASH=$(cast keccak "$(cast code "$GRAVEYARD" --rpc-url "$RPC_URL")")
ENS_RUNTIME_HASH=$(cast keccak "$(cast code "$ENS" --rpc-url "$RPC_URL")")
BASE_RUNTIME_HASH=$(cast keccak "$(cast code "$BASE" --rpc-url "$RPC_URL")")
echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK step=$STEP"
echo "PREFLIGHT graveyard=$GRAVEYARD codehash=$GRAVEYARD_RUNTIME_HASH"
echo "PREFLIGHT ens=$ENS codehash=$ENS_RUNTIME_HASH base=$BASE codehash=$BASE_RUNTIME_HASH"

[ "$GRAVEYARD_RUNTIME_HASH" = "$GRAVEYARD_HASH" ] || { echo "ABORT: Graveyard codehash changed"; exit 1; }
[ "$ENS_RUNTIME_HASH" = "$ENS_HASH" ] || { echo "ABORT: ENSRegistry codehash changed"; exit 1; }
[ "$BASE_RUNTIME_HASH" = "$BASE_HASH" ] || { echo "ABORT: BaseRegistrar codehash changed"; exit 1; }

: "${NAME_LABEL:?set NAME_LABEL to the ENSv1 .eth label (without .eth)}"
NODE=$(cast namehash "${NAME_LABEL}.eth")
LABEL_ID=$(cast keccak "$NAME_LABEL")
OWNER=$(cast call "$ENS" "owner(bytes32)(address)" "$NODE" --rpc-url "$RPC_URL")
RESOLVER=$(cast call "$ENS" "resolver(bytes32)(address)" "$NODE" --rpc-url "$RPC_URL")
EXPIRES=$(cast call "$BASE" "nameExpires(uint256)(uint256)" "$LABEL_ID" --rpc-url "$RPC_URL" | awk '{print $1}')
STATUS=$(cast call "$ETH_REGISTRY" "getStatus(uint256)(uint8)" "$LABEL_ID" --rpc-url "$RPC_URL" | awk '{print $1}')
V2EXPIRY=$(cast call "$ETH_REGISTRY" "getExpiry(uint256)(uint64)" "$LABEL_ID" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "PREFLIGHT name=$NAME_LABEL.eth node=$NODE labelId=$LABEL_ID"
echo "PREFLIGHT v1Owner=$OWNER v1Resolver=$RESOLVER baseNameExpires=$EXPIRES v2Status=$STATUS v2Expiry=$V2EXPIRY"
echo "PREFLIGHT graveyardNativeWei=$(cast balance "$GRAVEYARD" --rpc-url "$RPC_URL")"

SENDER=""
if [ -n "${PRIVATE_KEY:-}" ]; then
  SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
  SENDER_ETH=$(cast balance "$SENDER" --rpc-url "$RPC_URL")
  echo "PREFLIGHT sender=$SENDER eth_wei=$SENDER_ETH"
fi

cat <<'WARN'
WARNING (NO-GO): Graveyard holds no ETH/tokens; canonical ENSv2 resolution is not spoofed.
The stale ENSv1 resolver only redirects funds from a third-party legacy ENSv1-resolving payer
after the name's ENSv2 reservation lapses and a victim re-registers it (vitalik.eth v2 expiry
2544318709 = 2050-08-17, 23.6 years from this pin). No permissionless trigger, no protocol TVL,
realizable value now $0. Do not broadcast for profit.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX399" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
  : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL to Ethereum private relay (MEV Blocker/Flashbots Protect)}"
  [ -n "$SENDER" ] || { echo "ABORT: sender derivation failed"; exit 1; }
  BCAST_CHAIN=$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")
  [ "$BCAST_CHAIN" = "1" ] || { echo "ABORT: broadcast RPC chain id $BCAST_CHAIN != 1"; exit 1; }
  if [ "$STEP" = "setup" ]; then
    [ "$OWNER" = "$SENDER" ] || { echo "ABORT: sender $SENDER is not ENSv1 owner $OWNER of $NAME_LABEL.eth"; exit 1; }
    [ "${SENDER_ETH:-0}" -ge 30000000000000000 ] || { echo "ABORT: sender ETH ${SENDER_ETH:-0} < 0.03 ETH gas cushion"; exit 1; }
  else
    [ "$OWNER" = "$GRAVEYARD" ] || { echo "ABORT: node not owned by Graveyard"; exit 1; }
    [ "$RESOLVER" != "0x0000000000000000000000000000000000000000" ] || { echo "ABORT: resolver already zero"; exit 1; }
    [ "${SENDER_ETH:-0}" -ge 5000000000000000 ] || { echo "ABORT: sender ETH ${SENDER_ETH:-0} < 0.005 ETH gas cushion"; exit 1; }
  fi
  echo "BROADCASTING STEP=$STEP from $SENDER"
  STEP="$STEP" NAME_LABEL="$NAME_LABEL" ATTACKER_RESOLVER="${ATTACKER_RESOLVER:-}" forge script script/Ens.s.sol:Ens --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no signing, no broadcast): running fork simulation at pinned Ethereum block 26740779."
  forge test --match-path test/Ex399Fork.t.sol -vv --fuzz-runs 1000
  echo "DRY-RUN complete: no transaction signed or broadcast."
fi
