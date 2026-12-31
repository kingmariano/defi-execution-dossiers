#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?Set RPC_URL to a Monad (143), BSC (56), Soneium (1868) or Mode (34443) RPC endpoint}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
case "$CHAIN_ID" in
  143) DIAMOND="0x787C474B8A86354d0F5f19FB599a5FC7662A265f" ;;
  56)  DIAMOND="0xf1afD3bbEeFE61042b2B29F42d65F71ac5bC881e" ;;
  1868) DIAMOND="0x7E36665858D17FD1CbFd4Fd464d2a3Da49aa3B9d" ;;
  34443) DIAMOND="0x37Cb37b752DBDcd08A872e7dfec256A216C7144C" ;;
  *) echo "ABORT: unsupported chain id $CHAIN_ID (expected 143, 56, 1868, 34443)" >&2; exit 1 ;;
esac

CODE_LEN_HEX="$(cast code --rpc-url "$RPC_URL" "$DIAMOND" | sed 's/^0x//')"
CODE_LEN=$(( ${#CODE_LEN_HEX} / 2 ))
if [ "$CODE_LEN" != "935" ]; then
  echo "ABORT: diamond code length is $CODE_LEN bytes, expected 935 (deployment upgraded/changed)" >&2
  exit 1
fi

GAS_PRICE="$(cast gas-price --rpc-url "$RPC_URL")"
MAX_GAS_PRICE_WEI="${MAX_GAS_PRICE_WEI:-300000000000}" # default 300 gwei; override per chain if needed
if [ "$GAS_PRICE" -gt "$MAX_GAS_PRICE_WEI" ]; then
  echo "ABORT: gas price $GAS_PRICE wei > $MAX_GAS_PRICE_WEI wei; dust sweep uneconomic" >&2
  exit 1
fi

echo "PREFLIGHT OK chain=$CHAIN_ID block=$(cast block-number --rpc-url "$RPC_URL") gasPrice=$GAS_PRICE diamond=$DIAMOND codeBytes=$CODE_LEN"

if [ "${1:-}" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "ABORT: pass CONFIRM_BROADCAST=YES with --broadcast" >&2
    exit 1
  fi
  if [ "${ACKNOWLEDGE_DUST_NO_GO:-NO}" != "YES" ]; then
    echo "ABORT: verdict is NO-GO (max on-chain net ~\$0.19 across all chains; best all-in ~\$0.034 < \$5). Set ACKNOWLEDGE_DUST_NO_GO=YES to sweep dust anyway." >&2
    exit 1
  fi
  : "${PRIVATE_KEY:?Set PRIVATE_KEY for broadcast}"
  TARGET_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  if [ -z "${PRIVATE_RPC_URL:-}" ]; then
    echo "WARN: PRIVATE_RPC_URL not set; using public RPC. Use a private RPC on BSC (bloXroute/48Club); Monad/Soneium/Mode sequencer ordering has no canonical Flashbots relay."
  fi
  DRY_RUN=false forge script script/Sweep.s.sol:SweepScript \
    --rpc-url "$TARGET_RPC" --broadcast -vvvv
else
  echo "DRY-RUN mode (no --broadcast). Simulating on fork; no tx will be sent."
  if [ -n "${FORK_BLOCK:-}" ]; then
    DRY_RUN=true forge script script/Sweep.s.sol:SweepScript \
      --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" -vvvv
  else
    DRY_RUN=true forge script script/Sweep.s.sol:SweepScript \
      --fork-url "$RPC_URL" -vvvv
  fi
fi
