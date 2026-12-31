#!/usr/bin/env bash
# EX-426 guarded runner. Default = read-only fork preflight (no key, no broadcast).
# Broadcast requires CONFIRM_BROADCAST=1, PRIVATE_KEY, RPC_URL and fresh Avalanche head.
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (Avalanche C-Chain RPC; chain 43114)}"
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "[dry-run] CONFIRM_BROADCAST!=1 -> read-only fork preflight at block 104491238"
  forge test --match-test "test_preflight_state|test_fork_current_attack_2" -vv
  exit 0
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never on command line)}"
export N_REBASE="${N_REBASE:-2}"
export SEED_WEI="${SEED_WEI:-100000000000000}"
python3 - "$RPC_URL" <<'PY'
import json,sys,time,urllib.request
rpc=sys.argv[1]
def rpc_call(m,p):
    req=urllib.request.Request(rpc,data=json.dumps({"jsonrpc":"2.0","id":1,"method":m,"params":p}).encode(),headers={"content-type":"application/json"})
    return json.load(urllib.request.urlopen(req,timeout=20))["result"]
bn=int(rpc_call("eth_blockNumber",[]),16)
blk=rpc_call("eth_getBlockByNumber",[hex(bn),False])
ts=int(blk["timestamp"],16)
if time.time()-ts > 300:
    print("ABORT: Avalanche latest block older than 300s"); sys.exit(2)
print("liveness ok block",bn,"age_s",int(time.time()-ts))
PY
echo "[broadcast] guarded broadcast N_REBASE=$N_REBASE SEED_WEI=$SEED_WEI"
forge script script/MidasAttack.s.sol:MidasAttackScript --rpc-url "$RPC_URL" --broadcast --slow -vvvv
