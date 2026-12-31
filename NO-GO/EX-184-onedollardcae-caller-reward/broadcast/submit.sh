#!/usr/bin/env bash
# Guarded EX-184 launcher (NO-GO package: no live funded batch; victim required).
# Default mode = DRY RUN preflight. Broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX184.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to an Arbitrum One (42161) RPC}"
MAIN=0xA87619dEFaa9b63F5D78eA69a4fBAdEa7341347e
ORACLE=0xf0A358c3Eb979F7EFBb2Fd5F69899eaDaeC97d80
DCAE=0x0c083720131a22F576815EE6a691c7Ed94E86Ab3
USDC=0xaf88d065e77c8cC2239327C5EDb3A432268e5831

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "42161" ]; then echo "ABORT: chain id $CHAIN_ID != 42161" >&2; exit 1; fi
for pair in "$MAIN:0x4d04897c9db31714c4dd372e1cb3caa18ba9e4a379777dab4107ccc422cca35f" "$ORACLE:0xc7420e0d0f6e548feae67309436795bac7e6f651625978404c4c282d80c4dbf2" "$DCAE:0x2e9baa88de0e965ec1402dfe2257c62a7aab2e83b0ba7158356126ae06ff4936"; do
  a="${pair%%:*}"; want="${pair##*:}"
  got="$(cast keccak "$(cast code "$a" --rpc-url "$RPC_URL")")"
  [ "$got" = "$want" ] || { echo "ABORT: codehash mismatch for $a: $got != $want" >&2; exit 1; }
done
TOTAL_USERS="$(cast call "$MAIN" 'totalUsers()(uint64)' --rpc-url "$RPC_URL" | awk '{print $1}')"
USDC_BAL="$(cast call "$USDC" 'balanceOf(address)(uint256)' "$MAIN" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "EX-184 preflight: chain=42161 totalUsers=$TOTAL_USERS contractUSDC=$USDC_BAL (batch 1 has 2 historical zero-balance users; no live funded victim)"

if [ "${CONFIRM_BROADCAST:-}" = "YES_I_UNDERSTAND_EX184" ]; then
  case "$RPC_URL" in
    *arbitrum.io*|*blastapi.io*|*publicnode.com*|*drpc.org*|*blockpi.network*)
      if [ "${ALLOW_PUBLIC_RPC:-}" != "YES_I_UNDERSTAND" ]; then
        echo "ABORT: use a private/trusted Arbitrum RPC for broadcast (or set ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND)" >&2; exit 1
      fi;;
  esac
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never commit)}"
  echo "BROADCASTING EX-184 (NO-GO unless a new funded victim exists in batch 1; script aborts if none)."
  DRY_RUN=0 forge script script/Ex184Execute.s.sol:Ex184Execute --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY RUN (no --broadcast): preflight only; no victim/funds moved."
  DRY_RUN=1 forge script script/Ex184Execute.s.sol:Ex184Execute --rpc-url "$RPC_URL" -vvvv
  echo "Dry run complete. Broadcast only with CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX184 bash submit.sh (requires a live funded batch 1)."
fi
