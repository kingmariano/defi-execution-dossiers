#!/usr/bin/env bash
# EX-261 guarded launcher. Default = dry-run preflight/simulation.
# NO-GO package: at fresh pin 251600573 all six known residual victims are drained
# (swept in tx 0x6e847c89... at block 251419354). Minimum live extractable = $0.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi
: "${RPC_URL:?set RPC_URL to a Sei mainnet RPC (chain 1329)}"
ROUTER_VERSION="${ROUTER_VERSION:-v1}"
RECIPIENT="${RECIPIENT:-}"
case "$ROUTER_VERSION" in
  v1)
    ROUTER=0x1415E8eeC45DAE07E7bBdf57A88ea0a309233617
    ROUTER_HASH=0x228d517509b38eff4ddb0a82fa8365ef182b71119b43a0d1a70d8cedb93d514d
    TOKEN="${TOKEN:-0x160345fC359604fC6e70E3c5fAcbdE5F7A9342d8}"
    VICTIM="${VICTIM:-0x8C18A9678db391A7b7471E4132aF515e0feDd2Be}"
    ;;
  v2)
    ROUTER=0x14bb98581Ac1F1a43fD148db7d7D793308Dc4d80
    ROUTER_HASH=0x39f393386fe428a7ffbe810ec515a563300bd085d0e32fe53d0653840990900a
    TOKEN="${TOKEN:-0x160345fC359604fC6e70E3c5fAcbdE5F7A9342d8}"
    VICTIM="${VICTIM:-0x8C18A9678db391A7b7471E4132aF515e0feDd2Be}"
    ;;
  v2_alt)
    ROUTER=0x9B3Efd04E573cC674AaDb32679d6cCeE24502917
    ROUTER_HASH=0xa55b11e2fea5aa0911c2b21b3711076fd414a7c12405ce0cdc9725813f0c2590
    TOKEN="${TOKEN:-0x160345fC359604fC6e70E3c5fAcbdE5F7A9342d8}"
    VICTIM="${VICTIM:-0x8C18A9678db391A7b7471E4132aF515e0feDd2Be}"
    ;;
  *) echo "ABORT: unknown ROUTER_VERSION=$ROUTER_VERSION" >&2; exit 2;;
esac
EXPECTED_CHAIN=1329
chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "$EXPECTED_CHAIN" ]]; then echo "ABORT: chain id $chain_id != $EXPECTED_CHAIN" >&2; exit 1; fi
latest=$(cast block-number --rpc-url "$RPC_URL")
LIVE_BAL=$(cast call "$TOKEN" "balanceOf(address)(uint256)" "$VICTIM" --rpc-url "$RPC_URL" | awk '{print $1}')
ALLOW=$(cast call "$TOKEN" "allowance(address,address)(uint256)" "$VICTIM" "$ROUTER" --rpc-url "$RPC_URL" | awk '{print $1}')
OWNER=$(cast call "$ROUTER" "owner()(address)" --rpc-url "$RPC_URL")
echo "EX-261 preflight version=$ROUTER_VERSION chain=$chain_id latest_block=$latest router=$ROUTER owner=$OWNER token=$TOKEN victim=$VICTIM balance_raw=$LIVE_BAL allowance_raw=$ALLOW"
if [[ "$OWNER" != "0x4e59b44847b379578588920cA78FbF26c0B4956C" ]]; then echo "ABORT: router owner changed (not Arachnid locked owner)" >&2; exit 1; fi
if [[ "$LIVE_BAL" == "0" ]]; then echo "ABORT: NO LIVE VICTIM BALANCE — known residual victim drained at block 251419354; NO-GO, expected net \$0" >&2; exit 1; fi
if [[ "$ALLOW" == "0" ]]; then echo "ABORT: victim allowance to router is zero" >&2; exit 1; fi
echo "WARNING: NO-GO package — live residual at fresh pin was \$0; any nonzero balance here would be newly deposited and should be checked against indexer/allowance scan first."
if [[ "$MODE" == "--dry-run" ]]; then
  echo "mode=DRY_RUN (no key, no broadcast); simulating on local fork..."
  DRY_RUN=1 ROUTER_VERSION="$ROUTER_VERSION" TOKEN="$TOKEN" VICTIM="$VICTIM" ${RECIPIENT:+RECIPIENT="$RECIPIENT"} forge script script/EX261Drain.s.sol:EX261Drain --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete; no transaction broadcast."
  exit 0
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY env for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX261" ]]; then echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX261" >&2; exit 1; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_ACCEPT_ZERO_RESIDUAL" ]]; then echo "ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_ZERO_RESIDUAL to proceed anyway" >&2; exit 1; fi
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
bchain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bchain" != "$EXPECTED_CHAIN" ]]; then echo "ABORT: broadcast RPC chain $bchain != $EXPECTED_CHAIN" >&2; exit 1; fi
DRY_RUN=0 ROUTER_VERSION="$ROUTER_VERSION" TOKEN="$TOKEN" VICTIM="$VICTIM" ${RECIPIENT:+RECIPIENT="$RECIPIENT"} forge script script/EX261Drain.s.sol:EX261Drain --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
echo "Broadcast submitted. Verify victim balance decreased and recipient received tokens."
