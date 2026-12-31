#!/usr/bin/env bash
# EX-312 Lympo guarded launcher. VERDICT: NO-GO (caller-bound voucher; claim requires
# key of historical claimant 0x611909...). Dry-run default; broadcast requires explicit
# confirmation + PRIVATE_KEY whose address equals that historical claimant.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
if [ $# -gt 0 ]; then MODE="$1"; fi
case "$MODE" in --dry-run|--broadcast) ;; *) echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2;; esac

RPC_URL="${RPC_URL:?ABORT: export RPC_URL (Polygon mainnet chain id 137; no key-bearing URL in files)}"
CLAIM=0xD3d45c8cD27eBD7c7A6dFf85D49b448593EafE9a
SPORT=0x503836c8c3A453c57f58CC99B070F2E78Ec14fC0
TOP=0x611909B813359e3FAcC833812559E07dF37E418F
VERIFY=0x57765e6916408c2AC49ff84a8fb53d8c48738091
H_CLAIM=0x2d217d329311ab165416e23c9394589597f4722731913d48e663ed89fdccda0e

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "137" ]; then echo "ABORT: chain-id=$CHAIN_ID expected 137 (Polygon)" >&2; exit 1; fi
BLOCK="$(cast block-number --rpc-url "$RPC_URL")"
CODE="$(cast code "$CLAIM" --rpc-url "$RPC_URL")"
ACTUAL_HASH="$(cast keccak "$CODE")"
if [ "$ACTUAL_HASH" != "$H_CLAIM" ]; then echo "ABORT: claim codehash mismatch actual=$ACTUAL_HASH expected=$H_CLAIM" >&2; exit 1; fi
BAL="$(cast call "$SPORT" 'balanceOf(address)(uint256)' "$CLAIM" --rpc-url "$RPC_URL" | awk '{print $1}')"
OWNER="$(cast call "$CLAIM" 'owner()(address)' --rpc-url "$RPC_URL" | awk '{print $1}')"
VADDR="$(cast call "$CLAIM" 'verifyAddress()(address)' --rpc-url "$RPC_URL" | awk '{print $1}')"
if [ "${VADDR,,}" != "${VERIFY,,}" ]; then echo "ABORT: verifyAddress changed: $VADDR" >&2; exit 1; fi
TOP_CODE="$(cast code "$TOP" --rpc-url "$RPC_URL")"
if [ "$TOP_CODE" != "0x" ]; then echo "ABORT: historical claimant no longer an EOA: $TOP_CODE" >&2; exit 1; fi
GP="$(cast gas-price --rpc-url "$RPC_URL")"

echo "EX-312 preflight (NO-GO: caller-bound voucher)"
echo "  chain_id=137 block=$BLOCK claim=$CLAIM codehash=$ACTUAL_HASH"
echo "  owner=$OWNER verifyAddress=$VADDR claim_SPORT_balance_wei=$BAL gas_price_wei=$GP"
echo "  historical_claimant=$TOP code=0x (EOA, nonce 98); only this caller passes verify()."
echo "  expected replay loop: 27 x 7890 SPORT = 213030 SPORT, leaves 518.461256456 SPORT; ~2.0M gas."

if [ "$MODE" = "--dry-run" ]; then
  echo "  mode=DRY_RUN (read-only preflight + local simulated claim; sends nothing)"
  DRY_RUN=1 forge script script/LympoReplay.s.sol:LympoReplay --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction broadcast."
  echo "NO-GO: cannot execute without the historical claimant's private key; do not broadcast from any other key."
  exit 0
fi

if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX312_CONDITIONAL_KEY" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX312_CONDITIONAL_KEY" >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never store it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
if [ "${SENDER,,}" != "${TOP,,}" ]; then
  echo "ABORT: signer $SENDER is not historical claimant $TOP; caller-bound verify() rejects all other senders." >&2
  exit 1
fi
echo "  broadcast sender=$SENDER (historical claimant); submitting via bloxroute/private RPC if configured or RPC_URL"
DRY_RUN=0 forge script script/LympoReplay.s.sol:LympoReplay --rpc-url "$RPC_URL" --broadcast -vvv
echo "BROADCAST complete."
