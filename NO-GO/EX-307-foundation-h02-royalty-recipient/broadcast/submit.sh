#!/usr/bin/env bash
# EX-307 Ethereum mainnet submission wrapper. NO-GO: victim-gated path; use only for audit reproduction.
# Submit through Flashbots Protect REDACTED or MEV Blocker https://rpc.mevblocker.io.
set -euo pipefail
cd "$(dirname "$0")"

: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX307_NO_GO" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO" >&2; exit 1; }
RPC="${PRIVATE_RPC_URL:-REDACTED}"
export RPC_URL="$RPC"
CHAIN=$(cast chain-id --rpc-url "$RPC")
[ "$CHAIN" = "1" ] || { echo "ABORT: chain id $CHAIN != 1" >&2; exit 1; }
MARKET=0xcDA72070E455bb31C7690a170224Ce43623d0B6f
MARKET_UTILS=0xB6D575c22872621F8C99ad5384E818Be22454af3
[ "${MARKET_UTILS,,}" = "$(cast call "$MARKET" "getMarketUtilsAddress()(address)" --rpc-url "$RPC" | tr -d '\n' | tr 'A-F' 'a-f')" ] || { echo "ABORT: MarketUtils changed" >&2; exit 1; }
CODE=$(cast code "$MARKET_UTILS" --rpc-url "$RPC")
[ $(( (${#CODE}-2)/2 )) -eq 6561 ] || { echo "ABORT: MarketUtils code size changed" >&2; exit 1; }
ACTION="${ACTION:-deploy}"
echo "Preflight OK: Ethereum chain_id=1 MarketUtils OK. Submitting via private RPC (Flashbots Protect/MEV Blocker). ACTION=$ACTION"
exec bash run.sh --broadcast
