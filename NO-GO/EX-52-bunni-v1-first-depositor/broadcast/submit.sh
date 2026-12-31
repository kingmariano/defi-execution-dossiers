#!/usr/bin/env bash
# EX-52 private-mempool submission wrapper — Ethereum mainnet (chain id 1).
# VERDICT: NO-GO. Default is refusal/preflight; requires explicit confirmations.
# Ethereum private mempool options: Flashbots Protect (REDACTED),
# MEV Blocker (https://rpc.mevblocker.io), bloXroute, Merkle, Titan.
# Never put keys in files; PRIVATE_KEY and PRIVATE_RPC_URL come from env.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to a standard Ethereum RPC for preflight (no key in file)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-52 is NO-GO; set CONFIRM_NO_GO_OVERRIDE=YES only after observing a victim deposit" >&2; exit 1; }

PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-REDACTED}"
HUB=0xb5087F95643A9a4069471A28d32C569D9bd57fE4
HUB_HASH=0xdbdf3c2cae70d920fdc1bfc5a216666531effacc69dbf986cc7097bbf9749c7e
SAFE=0x9a8FEe232DCF73060Af348a1B62Cdb0a19852d13

CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN" = "1" ] || { echo "ABORT: wrong chain id $CHAIN" >&2; exit 1; }
HASH=$(cast keccak "$(cast code "$HUB" --rpc-url "$RPC_URL")")
[ "$HASH" = "$HUB_HASH" ] || { echo "ABORT: BunniHub codehash changed: $HASH" >&2; exit 1; }
OWNER=$(cast call "$HUB" "owner()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
[ "$OWNER" = "$SAFE" ] || { echo "ABORT: owner changed" >&2; exit 1; }
echo "Preflight OK: Ethereum mainnet chain_id=1, BunniHub codehash/owner OK"
echo "Private submission route: PRIVATE_RPC_URL(default REDACTED; alternatives https://rpc.mevblocker.io, bloXroute, Merkle, Titan)"
echo "STAGE=${STAGE:-arm} EXECUTOR=${EXECUTOR:-} FUND_USDC=${FUND_USDC:-} FUND_WETH=${FUND_WETH:-} DONATION_LIQUIDITY=${DONATION_LIQUIDITY:-}"

: "${STAGE:?set STAGE=arm|harvest}"
read -r -p "Type PRIVATE-BROADCAST to send via $PRIVATE_RPC_URL: " ok
[ "$ok" = "PRIVATE-BROADCAST" ] || { echo "aborted"; exit 1; }
STAGE="$STAGE" forge script script/BunniFirstDepositor.s.sol:BunniFirstDepositorScript \
  --rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation -vvvv
