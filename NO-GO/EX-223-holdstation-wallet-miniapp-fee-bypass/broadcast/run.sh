#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://worldchain-mainnet.g.alchemy.com/public}"
export RPC_URL
ROUTER="0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0"
IMPL="0x7f0D3344645e36B6bE213ABC658e5502C800c0A2"
CONFIRM="YES_I_UNDERSTAND_EX223_NO_GO"
IMPL_SLOT="0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"

echo "== EX-223 Holdstation Wallet miniapp zero-fee demo (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "480" ]]; then echo "ABORT: chain id $CHAIN_ID != 480"; exit 1; fi

CODE="$(cast code "$ROUTER" --rpc-url "$RPC_URL")"
CODE_SIZE=$(( (${#CODE} - 2) / 2 ))
if [[ "$CODE_SIZE" != "806" ]]; then echo "ABORT: proxy code size $CODE_SIZE != 806"; exit 1; fi

IMPL_CODE="$(cast code "$IMPL" --rpc-url "$RPC_URL")"
IMPL_SIZE=$(( (${#IMPL_CODE} - 2) / 2 ))
if [[ "$IMPL_SIZE" != "10002" ]]; then echo "ABORT: impl code size $IMPL_SIZE != 10002"; exit 1; fi

SLOT="$(cast storage "$ROUTER" "$IMPL_SLOT" --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${SLOT,,}" != "0x0000000000000000000000007f0d3344645e36b6be213abc658e5502c800c0a2" ]]; then
  echo "ABORT: EIP-1967 implementation slot changed: $SLOT"; exit 1
fi

OWNER="$(cast call "$ROUTER" 'owner()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
FEE="$(cast call "$ROUTER" 'feeReceiver()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${OWNER,,}" != "0xd77982dfa1cb0fc3e22e2d353dbe0e9b4f1d60d9" ]]; then echo "ABORT: owner changed: $OWNER"; exit 1; fi
if [[ "${FEE,,}" != "0x23e84cfd390c73db75f56efdd5a83155dd9b4e23" ]]; then echo "ABORT: feeReceiver changed: $FEE"; exit 1; fi
TARGET_OK="$(cast call "$ROUTER" 'swapTargets(address)(bool)' 0x4200000000000000000000000000000000000006 --rpc-url "$RPC_URL" | awk '{print $1}')"
if [[ "$TARGET_OK" != "true" ]]; then echo "ABORT: WETH target not allowlisted"; exit 1; fi

WLD_BAL="$(cast call 0x2cFc85d8E48F8EAB294be644d9E25C3030863003 'balanceOf(address)(uint256)' "$ROUTER" --rpc-url "$RPC_URL" | awk '{print $1}')"
USDC_BAL="$(cast call 0x79A02482A880bCE3F13e09Da970dC34db4CD24d1 'balanceOf(address)(uint256)' "$ROUTER" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "Preflight OK: chain=480 proxy=$ROUTER size=$CODE_SIZE impl=$IMPL size=$IMPL_SIZE"
echo "Held residual WLD=$WLD_BAL USDC.e=$USDC_BAL (owner-only; no unprivileged sweep path)"
echo "NOTE: zero-fee call is an own-swap fee discount, not profit; NO-GO."

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "WARNING: broadcasting the NO-GO demo wrap (default 0.001 ETH; zero Holdstation fee)."
  forge script script/HoldstationZeroFeeDemo.s.sol:HoldstationZeroFeeDemo --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default). No transaction will be sent."
  echo "To broadcast the demo after reading REPORT.md: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> bash submit.sh"
  forge script script/HoldstationZeroFeeDemo.s.sol:HoldstationZeroFeeDemo --rpc-url "$RPC_URL" -vvvv
fi
