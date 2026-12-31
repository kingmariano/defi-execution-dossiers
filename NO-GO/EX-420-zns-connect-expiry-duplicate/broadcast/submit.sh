#!/usr/bin/env bash
# EX-420 explicit broadcast wrapper. VERDICT: NO-GO. Do not run without an independent verified
# buyer paying enough to net > $5 (required ask ~0.00525 ETH after 7% fees vs 0.002 ETH floor).
# Reads PRIVATE_KEY only from env; never pass keys on command line.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX420" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX420" >&2; exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_EX420_NO_MARKET" ]]; then
  echo "ABORT: NO-GO package. Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX420_NO_MARKET only with an independent verified buyer." >&2; exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never in files)}"
: "${BROADCAST_RPC_URL:?set BROADCAST_RPC_URL (Base RPC/private route; e.g. own node or base.merkle.io)}"
BASE_RPC_URL="${READ_RPC_URL:-${BASE_RPC_URL:-https://base-rpc.publicnode.com}}"
LABEL="${LABEL:-t}"
TARGET_TOKEN_ID="${TARGET_TOKEN_ID:-3085}"
export PRIVATE_KEY CONFIRM_BROADCAST="$CONFIRM_BROADCAST" ACKNOWLEDGE_NO_GO="$ACKNOWLEDGE_NO_GO" PHASE=register LABEL TARGET_TOKEN_ID

echo "Running read preflight before broadcast..."
BASE_RPC_URL="$BASE_RPC_URL" LABEL="$LABEL" TARGET_TOKEN_ID="$TARGET_TOKEN_ID" ./run.sh --preflight

# Boundary timing guard: query latest block timestamp and target expiry via fork read
read ts exp <<<"$(python3 - "$BASE_RPC_URL" "$LABEL" "$TARGET_TOKEN_ID" <<'PY'
import sys,json,subprocess
rpc,label,tok=sys.argv[1],sys.argv[2],sys.argv[3]
def rpc_call(m,p):
    import urllib.request
    req=urllib.request.Request(rpc,data=json.dumps({'jsonrpc':'2.0','id':1,'method':m,'params':p}).encode(),headers={'Content-Type':'application/json','User-Agent':'Mozilla/5.0'})
    return json.load(urllib.request.urlopen(req,timeout=30))['result']
blk=int(rpc_call('eth_blockNumber',[]),16)
b=rpc_call('eth_getBlockByNumber',[hex(blk),False])
ts=int(b['timestamp'],16)
# fetch expiry via cast JSON
out=subprocess.check_output(['cast','call','0x55B867a955e4384bcAc03eF7F2E492F68016C152','registryLookupById(uint256)((address,string,uint16,uint256))',tok,'--rpc-url',rpc,'--block',str(blk),'--json'],text=True)
j=json.loads(out)
expiry=int(j[0][3])
print(ts,expiry)
PY
)"
now=$(date +%s)
if (( exp == 0 )); then echo "ABORT: could not read expiry" >&2; exit 1; fi
if (( now > exp + 3 || now < exp - 120 )); then
  echo "ABORT: current unix $now not within boundary window of expiry $exp (Base block timestamp check required; run only at expiry)." >&2
  exit 1
fi
echo "Boundary window OK (now=$now expiry=$exp). Broadcasting..."
FOUNDRY_OUT="${TMPDIR:-/tmp}/ex420_forge_out" FOUNDRY_CACHE_PATH="${TMPDIR:-/tmp}/ex420_forge_cache" \
  PHASE=register CONFIRM_BROADCAST="$CONFIRM_BROADCAST" ACKNOWLEDGE_NO_GO="$ACKNOWLEDGE_NO_GO" LABEL="$LABEL" TARGET_TOKEN_ID="$TARGET_TOKEN_ID" \
  forge script src/EX420Expiry.s.sol:EX420Expiry --rpc-url "$BROADCAST_RPC_URL" --broadcast -vv
echo "Broadcast complete. Verify domainLookup($LABEL) and ownerOf(newId). Remember NO-GO economics: no observable exit."
