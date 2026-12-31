#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://sonic-rpc.publicnode.com}"
export RPC_URL
VAULT=0x95857D206f12384913B90dD88257A35901F3651D
STRATEGY=0xA5dFe9fB3E56845c31cd9C086a604aD86cb57e52
HOGLP=0x784DD93F3c42DCbF88D45E6ad6D3CC20dA169a60
GHOG=0x0e899dA2aD0817ed850ce68f7f489688E4D42D9D
CONFIRM=YES_I_UNDERSTAND_EX282_NO_GO

echo "== EX-282 Hand of God HogVault harvest JIT (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "146" ]]; then echo "ABORT: chain id $CHAIN_ID != 146"; exit 1; fi
for pair in "$VAULT:8021" "$STRATEGY:8670" "$HOGLP:15564" "$GHOG:4973"; do
  addr="${pair%%:*}"; want="${pair##*:}"
  code="$(cast code "$addr" --rpc-url "$RPC_URL")"; size=$(( (${#code}-2)/2 ))
  if [[ "$size" != "$want" ]]; then echo "ABORT: $addr code size $size != $want"; exit 1; fi
done
STRAT_FROM_VAULT="$(cast call "$VAULT" 'strategy()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${STRAT_FROM_VAULT,,}" != "${STRATEGY,,}" ]]; then echo "ABORT: vault strategy changed: $STRAT_FROM_VAULT"; exit 1; fi
PAUSED="$(cast call "$STRATEGY" 'paused()(bool)' --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "$PAUSED" != "false" ]]; then echo "ABORT: strategy paused"; exit 1; fi
SUPPLY="$(cast call "$VAULT" 'totalSupply()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
BAL="$(cast call "$VAULT" 'balance()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
GHOG_BAL="$(cast call "$GHOG" 'balanceOf(address)(uint256)' "$STRATEGY" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "Preflight OK: chain=146 vault_size=8021 strategy_size=8670 supply=$SUPPLY balance=$BAL strategyGHOG=$GHOG_BAL"
echo 'Expected all-in: gross <= ~$0.0213, net ~$0.016 (dust; threshold $5). VERDICT NO-GO.'

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required for broadcast"; exit 2; fi
  echo "WARNING: broadcasting NO-GO dust reproduction; you must already hold DEMO_HOGLP_WEI HOGLP."
  forge script script/EX282NoGoDemo.s.sol:EX282NoGoDemo --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default). No transaction will be sent."
  forge script script/EX282NoGoDemo.s.sol:EX282NoGoDemo --rpc-url "$RPC_URL" -vvvv
fi
