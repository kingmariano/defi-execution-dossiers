#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://rpc.bitkubchain.io}"
export RPC_URL
echo "[EX-205] DRY-RUN / simulation only (no --broadcast). Chain 96, target 0x69b12B2A719bD665d68f7c5a04d8399ABD682184"
echo "[EX-205] Expected on live state: net ~+0.0017 KUB (~\$0.00074) after 0.001 KUB fee + ~243k gas; NO-GO."
exec forge script script/Claim.s.sol:Claim --rpc-url "$RPC_URL" --legacy -vvvv
