#!/usr/bin/env bash
# EX-235 guarded launcher. Default = dry-run simulation. NO-GO dust package.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2; fi
: "${RPC_URL:?set RPC_URL to Polygon (137) or Base (8453) mainnet RPC}"
RECIPIENT="${RECIPIENT:?set RECIPIENT to your receiving address (0x...)}"

ROUTER=0x54EbB98508978fdF2464345f21594162617CDFa1
EXPECTED_CODEHASH=0x2797a104e3fca6f3be0038fcc32624293cb2bebf885691081b7567134f47d386
chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "137" && "$chain_id" != "8453" ]]; then echo "ABORT: chain id $chain_id not Polygon 137 or Base 8453" >&2; exit 1; fi
latest=$(cast block-number --rpc-url "$RPC_URL")
codehash=$(cast keccak "$(cast code "$ROUTER" --rpc-url "$RPC_URL")")
if [[ "$codehash" != "$EXPECTED_CODEHASH" ]]; then echo "ABORT: router codehash $codehash != $EXPECTED_CODEHASH" >&2; exit 1; fi
owner=$(cast call "$ROUTER" "owner()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
paused=$(cast call "$ROUTER" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
bps=$(cast call "$ROUTER" "soheilBps()(uint16)" --rpc-url "$RPC_URL" | awk '{print $1}')
native=$(cast balance "$ROUTER" --rpc-url "$RPC_URL")
echo "EX-235 preflight chain=$chain_id block=$latest router=$ROUTER codehash=$codehash owner=$owner paused=$paused soheilBps=$bps router_native_wei=$native"
if [[ "$paused" != "false" ]]; then echo "ABORT: router is paused" >&2; exit 1; fi
if [[ "$chain_id" == "137" ]]; then
  vbal=$(cast call 0x49182D15424263c042bF0b1307B0FDCA5ADAdb05 "balanceOf(address)(uint256)" "$ROUTER" --rpc-url "$RPC_URL" | awk '{print $1}')
  echo "EX-235 Polygon VIRTUAL stranded raw=$vbal (21 token rows in evidence; live state read at pinned block)"
else
  cbal=$(cast call 0xA8DEF24B9e5cF402E14D6f94e2e460499377d3aa "balanceOf(address)(uint256)" "$ROUTER" --rpc-url "$RPC_URL" | awk '{print $1}')
  echo "EX-235 Base CLAUDE stranded raw=$cbal (exit realizable ~$0.000015 only)"
fi
echo "WARNING: NO-GO dust package — local best net ~\$0.0325 on Polygon (<\$5 by >150x) and ~-\$0.0058 on Base; bridge minimum/fixed costs exceed gross."

if [[ "$MODE" == "--dry-run" ]]; then
  echo "mode=DRY_RUN (no key, no broadcast); simulating with fork cheatcodes..."
  DRY_RUN=1 RPC_URL="$RPC_URL" RECIPIENT="$RECIPIENT" forge script script/EX235Sweep.s.sol:EX235Sweep --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete; no transaction broadcast. Fork test: forge test --match-contract EX235PolygonTest --fork-url \$RPC_URL --fork-block-number 99927685 -vv (or EX235BaseTest / 77033463)"
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY env for --broadcast (never pass on command line or commit)}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX235" ]]; then echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX235" >&2; exit 1; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_ACCEPT_SUB5_DUST_PROFIT" ]]; then echo "ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_DUST_PROFIT to proceed" >&2; exit 1; fi
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
bchain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bchain" != "$chain_id" ]]; then echo "ABORT: broadcast RPC chain $bchain != $chain_id" >&2; exit 1; fi
echo "Broadcast sweeps only tokens already held (>=1 atomic unit) by the PRIVATE_KEY sender; approve is called inside script. Exit tokens afterward on Uniswap V3."
DRY_RUN=0 RPC_URL="$RPC_URL" RECIPIENT="$RECIPIENT" forge script script/EX235Sweep.s.sol:EX235Sweep --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
echo "Broadcast submitted. Verify router token balances are 0 and RECIPIENT received tokens; then swap on Uni V3 (Polygon SwapRouter02 0x68b3...5Fc45; Base 0x2626664c...e481)."
