#!/usr/bin/env bash
# EX-425 guarded runner. Default = read-only preflight/fork test (no key, no broadcast).
# Broadcast requires CONFIRM_BROADCAST=1, PRIVATE_KEY (pk of sender), RPC_URL, STAGE=1|2.
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (Canto RPC; chain 7700)}"
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "[dry-run] CONFIRM_BROADCAST!=1 -> running read-only fork preflight at block 21975909"
  forge test --match-test "test_preflight_frozen_state|test_fork_bond_single_pool|test_fork_jit_profit" -vv
  exit 0
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never on command line)}"
: "${STAGE:?set STAGE=1 (buy+deposit) or STAGE=2 (redeem+sell after >=3 days)}"
# Guard: Canto must be producing blocks. Abort if latest block timestamp is stale.
python3 - "$RPC_URL" <<'PY'
import json,sys,time,urllib.request
rpc=sys.argv[1]
req=urllib.request.Request(rpc,data=json.dumps({"jsonrpc":"2.0","id":1,"method":"eth_getBlockByNumber","params":["latest",False]}).encode(),headers={"content-type":"application/json"})
blk=json.load(urllib.request.urlopen(req,timeout=20))["result"]
ts=int(blk["timestamp"],16)
if time.time()-ts > 3600:
    print("ABORT: Canto latest block timestamp is stale by >1h (chain halted?): ts",ts); sys.exit(2)
print("liveness ok: block",int(blk["number"],16),"ts",ts)
PY
echo "[broadcast] guarded broadcast STAGE=$STAGE (key read from env inside Foundry script)"
forge script script/ManifestoBond.s.sol:ManifestoBond --rpc-url "$RPC_URL" --broadcast --slow -vvvv
