#!/usr/bin/env bash
# EX-186 Colors (Sonic chain 146) guarded launcher.
# Default: DRY-RUN (no keys, no signing, no broadcast). Fork-reproduces attack at pinned block.
# Broadcast requires explicit --broadcast + PRIVATE_KEY + SWAPPER_ADDRESS +
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX186 and ACKNOWLEDGE_BOUNDARY_RISK=YES_EX186.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

: "${RPC_URL:?set RPC_URL to a Sonic mainnet RPC (chain id 146)}"

EXP_TREASURY="0xd70ce39d1aa072c0ba5800a465c5d552496d7007211ccc8331480e9af161d392"
EXP_TREASURY_IMPL="0xe98726d58238496ede93f93e88c7b58e7bcf9a6114c9b8091aa3727d27fd2ab2"
EXP_BOARDROOM_IMPL="0x6aef813b42584adc5786b41c25313f36581f2b187bca099d3a72b94386dcbe61"
EXP_ORACLE="0x3c807479b9a54409b6a9df99d380d986dba16e399df6345320664bca43ff684e"
EXP_BLUE_PAIR="0x6571e2405a30827fb6d2b4be3745a655d06d5673d64b6d4b6502af3a37f685a6"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "146" ]]; then
  echo "ABORT: chain id=$chain_id, expected 146 (Sonic)" >&2
  exit 1
fi
check_hash() {
  local addr="$1" expected="$2" name="$3" actual
  actual=$(cast codehash --rpc-url "$RPC_URL" "$addr")
  if [[ "$actual" != "$expected" ]]; then
    echo "ABORT: $name codehash mismatch expected=$expected actual=$actual" >&2
    exit 1
  fi
}
check_hash 0xd8C33f436f3f14E424b3c61043c73c3365De20c2 "$EXP_TREASURY" "Treasury proxy"
check_hash 0xa588f7806a758d76d64b7f66a3963dea3bec2647 "$EXP_TREASURY_IMPL" "Treasury impl"
check_hash 0x139eaeAAf2A8066F0e86A00C78f730B87C302682 "$EXP_BOARDROOM_IMPL" "Boardroom impl"
check_hash 0x06666C289c6166Dc2EedAA8dB42C4451aCe78238 "$EXP_ORACLE" "BlueInThbOracle"
check_hash 0x962408C1758a9Ec73d421e13A5a2B88FE4dAB02e "$EXP_BLUE_PAIR" "DeFive BLUE pair"

BLOCK=$(cast block-number --rpc-url "$RPC_URL")
TS=$(cast block "$BLOCK" --rpc-url "$RPC_URL" -f timestamp)
EPOCH=$(cast call --rpc-url "$RPC_URL" 0xd8C33f436f3f14E424b3c61043c73c3365De20c2 'epoch()(uint256)' | awk '{print $1}')
NEXT=$(cast call --rpc-url "$RPC_URL" 0xd8C33f436f3f14E424b3c61043c73c3365De20c2 'nextEpochPoint()(uint256)' | awk '{print $1}')
OPRICE=$(cast call --rpc-url "$RPC_URL" 0xd8C33f436f3f14E424b3c61043c73c3365De20c2 'getPegTokenPrice(address)(uint256)' 0x11adA83cDD4771D280457bEeA4Fd130F67F6ECC7 | awk '{print $1}')
PRICEONE=1000000000000000000
CEIL=1000100000000000000
B=$(( (TS / 28800 + 1) * 28800 ))
echo "EX-186 preflight"
echo "  chain_id=$chain_id block=$BLOCK ts=$TS gas_price_wei=$(cast gas-price --rpc-url "$RPC_URL")"
echo "  treasury_epoch=$EPOCH nextEpochPoint=$NEXT (stale=$(( NEXT <= TS ? 1 : 0 ))) blue_price=$OPRICE"
echo "  next_8h_boundary_B=$B seconds_to_B=$(( B - TS ))"
if [[ "$NEXT" -gt "$TS" ]]; then
  echo "ABORT: Treasury is caught up (nextEpochPoint > now); 172-epoch backlog path no longer exists." >&2
  exit 1
fi
if [[ "$OPRICE" -gt "$CEIL" ]]; then
  echo "WARN: oracle already above ceiling; attack may be partway consumed."
fi
echo "  expected: 172 allocateSeigniorage calls, max 2.4% BLUE/epoch, attacker reward ~1,004,488 BLUE dumped into both BLUE pools -> ~655.43 wS net before bridge/gas"
echo "  explorer: https://sonicscan.org/address/0xd8C33f436f3f14E424b3c61043c73c3365De20c2"

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no key needed, no tx signed/broadcast)"
  echo "  Running fork reproduction at pinned block 84578816 (test/EX186Fork.t.sol)..."
  forge test --match-path test/EX186Fork.t.sol -vv
  echo "  Running swap quote tests at pinned block 84578816 (test/EX186Swaps.t.sol)..."
  forge test --match-path test/EX186Swaps.t.sol -vv
  echo "  Running read-only driver plan..."
  python3 driver.py --dry-run
  echo "DRY-RUN complete. No transaction signed or broadcast."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY (from env only) for --broadcast}"
: "${SWAPPER_ADDRESS:?set SWAPPER_ADDRESS (deployed EX186ShadowSwapper) for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX186" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX186" >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_BOUNDARY_RISK:-}" != "YES_EX186" ]]; then
  echo "ABORT: set ACKNOWLEDGE_BOUNDARY_RISK=YES_EX186 (multi-block timing/oracle-boundary risk; use private bundle/direct submission)" >&2
  exit 1
fi
if [[ "${BROADCAST_RPC_URL:-}" != "" ]]; then
  BC=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
  [[ "$BC" == "146" ]] || { echo "ABORT: BROADCAST_RPC_URL chain=$BC expected 146" >&2; exit 1; }
  export RPC_URL="$BROADCAST_RPC_URL"
fi
echo "  mode=BROADCAST confirmed; running full multi-block orchestrator (driver.py --broadcast)"
python3 driver.py --broadcast
echo "BROADCAST complete. Verify receipts; do not reuse keys on shared hosts."
