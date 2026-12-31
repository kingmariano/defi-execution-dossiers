#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://rpc.linea.build}"
export RPC_URL
ROUTER="0x2532527F0c091F4aEbbE55847D16e3F4C6797F6C"
WETH="0xE5D7C2a44FfDdF6b295A15c148167daaAf5Cf34f"
OWNER="0xbd4a0f12293c54e4e8ad221271cf0d395dd60a71"
CONFIRM="YES_I_UNDERSTAND_EX246_NO_GO"

echo "== EX-246 WOWMAX Linea native-drain demo (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "59144" ]]; then echo "ABORT: chain id $CHAIN_ID != 59144"; exit 1; fi

CODE="$(cast code "$ROUTER" --rpc-url "$RPC_URL")"
CODE_SIZE=$(( (${#CODE} - 2) / 2 ))
if [[ "$CODE_SIZE" != "23105" ]]; then echo "ABORT: router code size $CODE_SIZE != 23105"; exit 1; fi

GOT_WETH="$(cast call "$ROUTER" 'WETH()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
GOT_OWNER="$(cast call "$ROUTER" 'owner()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${GOT_WETH,,}" != "${WETH,,}" ]]; then echo "ABORT: WETH changed: $GOT_WETH"; exit 1; fi
if [[ "${GOT_OWNER,,}" != "${OWNER,,}" ]]; then echo "ABORT: owner changed: $GOT_OWNER"; exit 1; fi

BAL="$(cast balance "$ROUTER" --rpc-url "$RPC_URL" --ether)"
BAL_WEI="$(cast balance "$ROUTER" --rpc-url "$RPC_URL")"
GP="$(cast gas-price --rpc-url "$RPC_URL")"
echo "Preflight OK: chain=59144 router=$ROUTER code=$CODE_SIZE balance=$BAL_WEI wei ($BAL ETH) gasPrice=$GP wei"
echo "NOTE: EX-246 is NO-GO: total router exposure is ~0.0001 ETH (< \$0.16, below \$5 threshold)."

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "WARNING: broadcasting tiny NO-GO demo drain to sender; expected gross ~0.0001 ETH less gas."
  forge script script/WowmaxDrainDemo.s.sol:WowmaxDrainDemo --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default). No transaction will be sent."
  echo "To broadcast the demo after reading REPORT.md: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> bash submit.sh"
  forge script script/WowmaxDrainDemo.s.sol:WowmaxDrainDemo --rpc-url "$RPC_URL" -vvvv
fi
