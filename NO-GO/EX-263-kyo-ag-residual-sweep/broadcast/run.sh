#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
: "${RPC_URL:?export RPC_URL (Robinhood Chain 4663 RPC; no key-bearing URLs)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (funded Robinhood gas key; never commit)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "4663" ]; then echo "ABORT: chain-id $CHAIN_ID != 4663" >&2; exit 1; fi

ROUTER="0xF9F3E372fC38260034a5811b41F831f1e052Afb4"
LOGIC="0x327E6a9C4dcFD787a4238F3D605555bfF54C36a2"
ROUTER_HASH="0x7e1355c602aae6821f5f65bf24b1b20c1449ea33908ad7b5def26855c8ac0337"
LOGIC_HASH="0xd03efeb472e34064a565ea57cb4756a9b7a5b75eb1b833be50e87d617f61b416"
TOKENS=(
  "0x51Ba8B360feE0C88bbe4fA613aA07A85086dab28"
  "0x7D5AfaBD12a30eC1e213BBcEfaCeD2ffbdE56948"
  "0xEf1645a18673B5e5374377ea28a784452b4DaC70"
  "0x15b36A51a52aFEDa7c82cE81C67B2f930F9e9130"
  "0x0EF3fcCbC4C73BE8BB14411cFe801df141e309C0"
  "0xa39d86CE85CaE7549dA7c8f9A59FC6D7148C7eFb"
  "0xDFbB3961e4fb060eCE169811d8881591D6A9a5aE"
  "0xA1e87F506118AD30D6A35102c6C1226A4830Dd52"
)
RHASH="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$ROUTER")")"
LHASH="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$LOGIC")")"
if [ "$RHASH" != "$ROUTER_HASH" ] || [ "$LHASH" != "$LOGIC_HASH" ]; then
  echo "ABORT: Router/Logic codehash changed ($RHASH / $LHASH)" >&2; exit 1
fi
EXPECTED=(
  "4000000000000000000000000"
  "2000000000000000000000000"
  "30000000000000000000000"
  "20000000000000000000"
  "18000000000000000000"
  "15000000000000000000"
  "1000000000000000000"
  "1000000000000000000"
)
for i in "${!TOKENS[@]}"; do
  t="${TOKENS[$i]}"
  b="$(cast call --rpc-url "$RPC_URL" "$t" 'balanceOf(address)(uint256)' "$LOGIC" | awk '{print $1}')"
  echo "preflight token $t logic_balance=$b expected=${EXPECTED[$i]}"
  if [ "$b" != "${EXPECTED[$i]}" ]; then
    echo "ABORT: residual balance changed for $t; re-price and re-evaluate (NO-GO threshold \$5)" >&2; exit 1
  fi
done
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER")"
echo "preflight sender=$SENDER balance_wei=$BAL"
if ! python3 -c 'import sys; sys.exit(0 if int(sys.argv[1]) >= int(sys.argv[2]) else 1)' "$BAL" 50000000000000; then
  echo "ABORT: sender needs >=0.00005 ETH for gas" >&2; exit 1
fi

if [ "$MODE" = "--dry-run" ]; then
  echo "NOTE: Verdict is NO-GO (gross ~\$0.053, net <\$0.04 before bridge; gas ~\$0.014). Dry-run only."
  if [ -n "${FORK_BLOCK:-}" ]; then
    forge script src/KyoSweep.s.sol:KyoSweepScript --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --slow -vvvv
  else
    forge script src/KyoSweep.s.sol:KyoSweepScript --fork-url "$RPC_URL" --slow -vvvv
  fi
elif [ "$MODE" = "--preflight-only" ]; then
  echo "preflight OK"
else
  echo "Refusing unknown mode '$MODE'; run without args for dry-run or use submit.sh" >&2; exit 2
fi
