#!/usr/bin/env bash
# Guarded launcher for EX-41 (Arch TradeIssuerV3 arbitrary _allowanceTarget, Polygon chain id 137).
# Default mode is --dry-run (no transaction is broadcast, PRIVATE_KEY is not read).
# NEVER broadcast unless CONFIRM_BROADCAST=YES and ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5USD
# are both set AND PRIVATE_KEY is present in the environment. Verdict is NO-GO (<$5 net).
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
if [[ $# -gt 0 ]]; then
  case "$1" in
    --dry-run|--broadcast) MODE="$1"; shift ;;
    *) echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2 ;;
  esac
fi

TI="0xdCB99117Ba207b996EE3c49eE6F8c0f1d371867A"
GOD="0x0C9Aa1e4B4E39DA01b7459607995368E4C38cFEF"
ISSUER="0x60F56236CD3C1Ac146BD94F2006a1335BaA4c449"
ROUTER="0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45"
WEB3="0xC4ea087fc2cB3a1D9ff86c676F03abE4F3EE906F"
EXPECTED_TI_CODEHASH="0x56aaf526ecc2e2a4eaea213e4f3341890bc9b1836ffc184ea3ee3f14d86e4d1c"

: "${RPC_URL:?set RPC_URL to a Polygon (chain id 137) RPC endpoint; never embed key-bearing URLs in files}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "137" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 137 (Polygon)." >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")
codehash=$(cast keccak "$(cast code "$TI" --rpc-url "$RPC_URL")")
if [[ "$codehash" != "$EXPECTED_TI_CODEHASH" ]]; then
  echo "ABORT: TradeIssuerV3 runtime codehash=$codehash, expected $EXPECTED_TI_CODEHASH (state changed)." >&2
  exit 1
fi
wizard=$(cast call "$GOD" "isWizard(address)(bool)" "$ISSUER" --rpc-url "$RPC_URL" | awk '{print $1}')
allowed=$(cast call "$TI" "isAllowedTarget(address)(bool)" "$ROUTER" --rpc-url "$RPC_URL" | awk '{print $1}')
web3_bal=$(cast call "$WEB3" "balanceOf(address)(uint256)" "$TI" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$wizard" != "true" || "$allowed" != "true" || "$web3_bal" == "0" ]]; then
  echo "ABORT: preflight failed wizard=$wizard routerAllowed=$allowed TI_WEB3=$web3_bal." >&2
  exit 1
fi

echo "EX-41 preflight"
echo "  chain_id=137 block=$block"
echo "  TradeIssuerV3=$TI codehash=$codehash"
echo "  ChamberGod=$GOD isWizard(ISSUER)=$wizard isAllowedTarget(ROUTER)=$allowed"
echo "  TI_WEB3_balance=$web3_bal (raw wei)"
echo "  VERDICT=NO-GO: gross full-exit ~\$1.75; below \$5 threshold; do not broadcast for profit."

if [[ "$MODE" == "--dry-run" ]]; then
  if [[ -z "${SENDER:-}" ]]; then
    echo "ABORT: set SENDER to your address for the read-only dry-run simulation." >&2
    exit 1
  fi
  echo "  mode=DRY_RUN (local simulation only; PRIVATE_KEY is deliberately ignored)."
  env -u PRIVATE_KEY SENDER="$SENDER" forge script script/ArchDrain.s.sol:ArchDrain \
    --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction signed or broadcast."
  exit 0
fi

# Broadcast mode: explicit double confirmation, key in env only, chain-id check on broadcast RPC.
if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast." >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-NO}" != "YES_I_UNDERSTAND_BELOW_5USD" ]]; then
  echo "ABORT: verdict is NO-GO. Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5USD and CONFIRM_BROADCAST=YES to override (not recommended)." >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in the environment for broadcast (never commit or echo it)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bcast_chain" != "137" ]]; then
  echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain, expected 137." >&2
  exit 1
fi
echo "  mode=BROADCAST (CONFIRM_BROADCAST=YES; NO-GO acknowledged). Submitting via BROADCAST_RPC_URL."
forge script script/ArchDrain.s.sol:ArchDrain \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
echo "BROADCAST submitted. Verify receipt independently; profit is below \$5 threshold."
