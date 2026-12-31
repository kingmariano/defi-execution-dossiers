#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

DIAMOND="0xF708e11A7C94abdE8f6217B13e6fE39C8b9cC0a6"
EXPECTED_CODEHASH="0x0335e74ab5aac447fe2b33e52d09f3b25460dbc1a5a26801a4329c7c474f5864"
ROUTER="0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45"

: "${RPC_URL:?Set RPC_URL to a Polygon RPC endpoint (chain id 137)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "137" ]; then
  echo "ABORT: chain id is $CHAIN_ID, expected 137 (Polygon)" >&2
  exit 1
fi

CODEHASH="$(cast codehash --rpc-url "$RPC_URL" "$DIAMOND")"
if [ "$CODEHASH" != "$EXPECTED_CODEHASH" ]; then
  echo "ABORT: diamond codehash $CODEHASH != $EXPECTED_CODEHASH" >&2
  exit 1
fi

WL="$(cast call --rpc-url "$RPC_URL" "$DIAMOND" 'isDexWhitelisted(address)(bool)' "$ROUTER")"
if ! echo "$WL" | grep -qi '^true'; then
  echo "ABORT: router $ROUTER is no longer whitelisted ($WL)" >&2
  exit 1
fi

BAL="$(cast balance --rpc-url "$RPC_URL" "$DIAMOND")"
if [ "$BAL" = "0" ]; then
  echo "ABORT: DZapDiamond native balance is zero (already swept)" >&2
  exit 1
fi

GAS_PRICE="$(cast gas-price --rpc-url "$RPC_URL")"
MAX_GAS_PRICE_WEI=2000000000000
if [ "$GAS_PRICE" -gt "$MAX_GAS_PRICE_WEI" ]; then
  echo "ABORT: gas price $GAS_PRICE wei > $MAX_GAS_PRICE_WEI wei; dust extraction uneconomic" >&2
  exit 1
fi

echo "PREFLIGHT OK chain=137 block=$(cast block-number --rpc-url "$RPC_URL") gasPrice=$GAS_PRICE diamondNativeWei=$BAL"

if [ "${1:-}" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "ABORT: pass CONFIRM_BROADCAST=YES with --broadcast" >&2
    exit 1
  fi
  if [ "${ACKNOWLEDGE_DUST_NO_GO:-NO}" != "YES" ]; then
    echo "ABORT: verdict is NO-GO (net ~\$0.095 all-in; max on-chain ~\$0.38 across chains, <\$5). Set ACKNOWLEDGE_DUST_NO_GO=YES to broadcast dust anyway." >&2
    exit 1
  fi
  : "${PRIVATE_KEY:?Set PRIVATE_KEY for broadcast}"
  TARGET_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  if [ -z "${PRIVATE_RPC_URL:-}" ]; then
    echo "WARN: PRIVATE_RPC_URL not set; using public RPC. Polygon PoS has a public mempool; set a bloXroute Polygon Protect/private endpoint for private submission."
  fi
  DRY_RUN=false forge script script/Drain.s.sol:DrainScript \
    --rpc-url "$TARGET_RPC" --broadcast -vvvv
else
  echo "DRY-RUN mode (no --broadcast). Simulating on fork; no tx will be sent."
  if [ -n "${FORK_BLOCK:-}" ]; then
    DRY_RUN=true forge script script/Drain.s.sol:DrainScript \
      --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" -vvvv
  else
    DRY_RUN=true forge script script/Drain.s.sol:DrainScript \
      --fork-url "$RPC_URL" -vvvv
  fi
fi
