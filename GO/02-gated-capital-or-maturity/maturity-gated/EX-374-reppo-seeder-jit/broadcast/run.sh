#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://mainnet.base.org}"
export RPC_URL
PM=0x5C563f853eb4db33005A5C1aD9290e8560254A80
SM=0x2629A8083065938B533b117704935D727270eE7A
VE=0x0EFBE19Cb7B07D934D01990a8989E9CaA98b9009
CONFIRM=YES_I_UNDERSTAND_EX374_RISK
ACTION="${1:-preflight}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "8453" ]] || { echo "ABORT: chain id $CHAIN_ID != 8453"; exit 1; }
for pair in "$SM:1033" "$PM:1033" "$VE:1033"; do
  addr="${pair%%:*}"; want="${pair##*:}"
  code="$(cast code "$addr" --rpc-url "$RPC_URL")"; size=$(( (${#code}-2)/2 ))
  [[ "$size" == "$want" ]] || { echo "ABORT: $addr proxy code size $size != $want"; exit 1; }
done
EPOCH="$(cast call "$VE" 'currentEpoch()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
END="$(cast call "$VE" 'epochEnd(uint256)(uint256)' "$EPOCH" --rpc-url "$RPC_URL" | awk '{print $1}')"
NOW="$(cast block latest --field timestamp --rpc-url "$RPC_URL")"
echo "Preflight: chain=8453 epoch=$EPOCH epochEnd=$END now=$NOW secondsLeft=$((END-NOW))"
for sid in 13 17 18 21 22; do
  EN="$(cast call "$SM" 'getSeedingEnabled(uint256)(bool)' "$sid" --rpc-url "$RPC_URL" | tr -d '\n')"
  EXT="$(cast call "$PM" 'getTotalSubnetExternalREPPOContributions(uint256,uint256)(uint256)' "$EPOCH" "$sid" --rpc-url "$RPC_URL" | awk '{print $1}')"
  SH="$(cast call "$SM" 'getSeederFeeShare(uint256)(uint8)' "$sid" --rpc-url "$RPC_URL" | awk '{print $1}')"
  [[ "$EN" == "true" ]] || { echo "ABORT: seeding disabled subnet $sid"; exit 1; }
  [[ "$EXT" == "0" ]] || { echo "ABORT: external seeder already present subnet $sid (total=$EXT)"; exit 1; }
  echo "  subnet $sid seedingEnabled=true seederShare=$SH% externalSeedings=0"
done
echo "Expected epoch-201 realizable: 175.5 REPPO + 780 EXY + 1950 LBM = 3.187529 USDC at live exits; gross now ~\$3.45 incl released Base ETH, net after funding/gas/bridge ~\$2.89 (<5 single epoch); repeatable stream projected to reach >=5 by epoch 214 (2027-01-25T13:26:01Z)."

if [[ "$ACTION" == "broadcast" ]]; then
  step="${2:-}"
  [[ "$step" == "seed" || "$step" == "claim" ]] || { echo "ABORT: usage: ./run.sh broadcast {seed|claim}"; exit 1; }
  [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]] || { echo "ABORT: set CONFIRM_BROADCAST=$CONFIRM"; exit 1; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required (never stored here)"; exit 1; }
  if [[ "$step" == "seed" && "$NOW" -ge "$END" ]]; then echo "ABORT: epoch already ended"; exit 1; fi
  if [[ "$step" == "claim" && "$NOW" -le "$END" ]]; then echo "ABORT: epoch not ended yet; wait until $END"; exit 1; fi
  if [[ "$step" == "seed" ]]; then
    forge script script/ReppoExecute.s.sol:ReppoExecute --sig "seed()" --rpc-url "$RPC_URL" --broadcast -vvv
  else
    forge script script/ReppoExecute.s.sol:ReppoExecute --sig "claim()" --rpc-url "$RPC_URL" --broadcast -vvv
  fi
else
  echo "DRY-RUN mode (default). No transaction sent."
  forge script script/ReppoExecute.s.sol:ReppoExecute --sig "preflight()" --rpc-url "$RPC_URL" -vv
  echo "Seed now (before epochEnd=$END) to capture epoch $EPOCH. After rollover run claim to sell tokens to USDC."
  echo "Broadcast (explicit): CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=... ./run.sh broadcast seed|claim"
fi
