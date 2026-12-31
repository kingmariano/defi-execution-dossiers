#!/usr/bin/env bash
# EX-333 Fantasy.top arbitrary NFT burn — Base (chain id 8453)
# DEFAULT = DRY-RUN (simulation only; no signing/broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX333 AND PRIVATE_KEY in env.
# VERDICT: NO-GO. This path only destroys a victim NFT; attacker net gain is 0 (negative after gas).
# Provided for audit/reproducibility only. Do not broadcast unless the NO-GO verdict changes.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
: "${RPC_URL:?ABORT: export RPC_URL (Base JSON-RPC, chain id 8453)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "8453" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 8453 (Base)" >&2; exit 2; }

EXCHANGE=0x944477131278F358285e1750c278342BE42DEc35
DELEGATE=0xEDf7FEd543af7925Aa6417b2e0C91Ba35d64f103
CARDS=0x806aB8Efb6b0Db382A76972AD97Fa830EEd1274E
[[ "$(cast code "$EXCHANGE" --rpc-url "$RPC_URL")" != "0x" ]] || { echo "ABORT: Exchange has no code" >&2; exit 2; }
EX_HASH="$(cast keccak "$(cast code "$EXCHANGE" --rpc-url "$RPC_URL")")"
ED_HASH="$(cast keccak "$(cast code "$DELEGATE" --rpc-url "$RPC_URL")")"
FC_HASH="$(cast keccak "$(cast code "$CARDS" --rpc-url "$RPC_URL")")"
[[ "$EX_HASH" == "0xacfd71fad5ba762fa895ba4a07d3c5b63f1ea0d38204854ef751c84aaac82ad6" ]] || { echo "ABORT: Exchange codehash mismatch: $EX_HASH" >&2; exit 2; }
[[ "$ED_HASH" == "0x7593335474af56be37233fc14dc174e8d64e955acd397889452c5adffa4c98a0" ]] || { echo "ABORT: ExecutionDelegate codehash mismatch: $ED_HASH" >&2; exit 2; }
[[ "$FC_HASH" == "0x2559960c23eb27af7a368f602a722c3b8d8c75c1db3516fd37845e5af178d8e0" ]] || { echo "ABORT: FantasyCards codehash mismatch: $FC_HASH" >&2; exit 2; }
PAUSED="$(cast call "$DELEGATE" 'paused()(bool)' --rpc-url "$RPC_URL")"
[[ "$PAUSED" == "false" ]] || { echo "ABORT: ExecutionDelegate is paused ($PAUSED)" >&2; exit 2; }
WL="$(cast call "$EXCHANGE" 'whitelistedCollections(address)(bool)' "$CARDS" --rpc-url "$RPC_URL")"
[[ "$WL" == "true" ]] || { echo "ABORT: FantasyCards not whitelisted" >&2; exit 2; }
TOKEN_ID="${TOKEN_ID:-759342}"
OWNER="$(cast call "$CARDS" 'ownerOf(uint256)(address)' "$TOKEN_ID" --rpc-url "$RPC_URL")" || { echo "ABORT: token $TOKEN_ID does not exist" >&2; exit 2; }
echo "Preflight OK: chain=8453 tokenId=$TOKEN_ID currentOwner=$OWNER exchangeHash=$EX_HASH"

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_BROADCAST_EX333" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX333" >&2; exit 2; }
  : "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
  SUBMIT_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  SUB_CHAIN="$(cast chain-id --rpc-url "$SUBMIT_RPC")"
  [[ "$SUB_CHAIN" == "8453" ]] || { echo "ABORT: submit RPC chain id $SUB_CHAIN != 8453" >&2; exit 2; }
  echo "BROADCAST ENABLED via configured submit RPC (Base sequencer/private route). NO-GO: destructive burn only."
  forge script script/Execute.s.sol:Execute --rpc-url "$SUBMIT_RPC" --broadcast --slow -vvvv
else
  echo "DRY-RUN: simulating on RPC_URL (no signing/broadcast)."
  forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vvvv
fi
