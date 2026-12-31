#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://rpc.berachain.com}"
export RPC_URL
CONFIRM="YES_I_UNDERSTAND_EX224_BROADCAST"
SCRIPT="script/OogaSweepBridge.s.sol:OogaSweepBridge"

echo "== EX-224 Ooga Booga OBExecutor sweep + rswETH LayerZero bridge (dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "80094" ]]; then echo "ABORT: chain id $CHAIN_ID != 80094"; exit 1; fi

check_size() {
  local addr="$1" want="$2" label="$3"
  local code size
  code="$(cast code "$addr" --rpc-url "$RPC_URL")"
  size=$(( (${#code} - 2) / 2 ))
  if [[ "$size" != "$want" ]]; then echo "ABORT: $label code size $size != $want"; exit 1; fi
}
check_size 0x062a2B0eeA575f659a1aaf18c1DF5D93E0528245 15621 "rswETH executor"
check_size 0x27F66bA3fDa600239F48526Bb26A1F8D5700ccf7 23292 "current executor"
check_size 0x12622Dae56eC7A25F6cfeB96DB88651c5BF7861d 24260 "pumpBTC executor A"
check_size 0x8430e3574EEb85b39B053B4022CfA27f951f48c7 22232 "pumpBTC executor B"
check_size 0x415744995e9D35A00189C216c37546E9139F5C2c 23938 "LBTC executor"
check_size 0x850CDF416668210ED0c36bfFF5d21921C7AdA3b8 12275 "rswETH token"

PEER="$(cast call 0x850CDF416668210ED0c36bfFF5d21921C7AdA3b8 'peers(uint32)(bytes32)' 30101 --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${PEER,,}" != "0x0000000000000000000000001486d39646cdee84619bd05997319545a8575079" ]]; then
  echo "ABORT: rswETH EID 30101 peer changed: $PEER"; exit 1
fi

RSWETH_BAL="$(cast call 0x850CDF416668210ED0c36bfFF5d21921C7AdA3b8 'balanceOf(address)(uint256)' 0x062a2B0eeA575f659a1aaf18c1DF5D93E0528245 --rpc-url "$RPC_URL" | awk '{print $1}')"
if [[ "$RSWETH_BAL" -lt 25967000000000000 ]]; then echo "ABORT: rswETH executor balance changed/drained: $RSWETH_BAL"; exit 1; fi
echo "Preflight OK: chain=80094, executor/token code sizes unchanged, rswETH balance=$RSWETH_BAL, peer=0x1486...079"

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "WARNING: broadcasting EX-224 sweep + rswETH LayerZero OFT send (sender must hold >= quoted BERA fee)."
  forge script "$SCRIPT" --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default). No transaction will be sent."
  echo "To broadcast: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> bash submit.sh"
  forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
fi
