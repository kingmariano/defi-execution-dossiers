#!/usr/bin/env bash
# Guarded wrapper for EX-43 Sherwood fee-undercharge reproduction (Robinhood Chain, chainId 4663).
# VERDICT: NO-GO (fee discount, not profit; own-capital round-trip loses the fee paid).
# Default = DRY RUN simulation. Broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX43.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL (Robinhood Chain 4663)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY (never commit)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "4663" ]; then
  echo "ABORT: chain id $CHAIN_ID != 4663" >&2; exit 1
fi

VAULT=0xf54013b8BE8fdFcF0CD1fD727c803F16c2450736
USDG=0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168
TREE=14693775075529201598590728741936983176528431875369740768001182182410900406598
ROOT=0x02e5ec79b67419fdfd714c4ecf597157b2c243949eaad5216b381c26a386ee28

[ "$(cast call "$VAULT" 'withdrawFeeBps()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')" = "50" ] || { echo "ABORT: withdrawFeeBps != 50" >&2; exit 1; }
[ "$(cast call "$VAULT" 'swapFeeBps()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')" = "50" ] || { echo "ABORT: swapFeeBps != 50" >&2; exit 1; }
NEXT="$(cast call "$VAULT" 'nextIndex(uint256)(uint32)' "$TREE" --rpc-url "$RPC_URL" | awk '{print $1}')"
[ "$NEXT" = "690" ] || { echo "ABORT: USDG tree nextIndex=$NEXT != 690 (proof stale)" >&2; exit 1; }
[ "$(cast call "$VAULT" 'getLastRoot(uint256)(bytes32)' "$TREE" --rpc-url "$RPC_URL" | awk '{print $1}')" = "$ROOT" ] || { echo "ABORT: USDG tree root changed" >&2; exit 1; }
[ "$(cast call "$VAULT" 'isKnownRoot(uint256,bytes32)(bool)' "$TREE" "$ROOT" --rpc-url "$RPC_URL" | awk '{print $1}')" = "true" ] || { echo "ABORT: root not known" >&2; exit 1; }

if [ "${SKIP_PROOF_GEN:-}" != "YES_I_UNDERSTAND" ]; then
  echo "Generating Groth16 deposit+split-withdrawal proof pair for sender (local artifacts)..."
  node gen_fee_proofs.js
fi

if [ "${CONFIRM_BROADCAST:-}" = "YES_I_UNDERSTAND_EX43" ]; then
  case "$RPC_URL" in
    *publicnode.com*|*drpc.org*|*mainnet.chain.robinhood.com*)
      if [ "${ALLOW_PUBLIC_RPC:-}" != "YES_I_UNDERSTAND" ]; then
        echo "ABORT: use a private/trusted Robinhood Chain RPC for broadcast (or set ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND)" >&2
        exit 1
      fi;;
  esac
  echo "BROADCASTING (confirmed). This will deposit 1000 USDG, split-withdraw ~997.5 USDG and pay 2.5 USDG protocol fee: net -2.5 USDG before gas."
  forge script script/FeeUndercharge.s.sol:FeeUnderchargeScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY RUN (no --broadcast). Simulating deposit + split withdrawal on live state..."
  forge script script/FeeUndercharge.s.sol:FeeUnderchargeScript --rpc-url "$RPC_URL" -vvvv
  echo "Dry run complete. To broadcast (NOT PROFITABLE): CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX43 bash submit.sh"
fi
