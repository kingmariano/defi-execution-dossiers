#!/usr/bin/env python3
"""Live read-only sibling check for Reverse protocol's 3 Arbitrum contracts."""
import json, os, datetime, requests
from eth_utils import keccak
from eth_abi import encode, decode
HERE=os.path.dirname(os.path.abspath(__file__))
RPC="https://arb1.arbitrum.io/rpc"
sel=lambda s: keccak(text=s)[:4]
def call(to,sig,types=(),args=(),out=("uint256",)):
    data="0x"+(sel(sig)+(encode(list(types),list(args)) if types else b"")).hex()
    r=requests.post(RPC,json={"jsonrpc":"2.0","id":1,"method":"eth_call","params":[{"to":to,"data":data},"latest"]},timeout=30).json()
    if "error" in r: return {"error":r["error"]}
    v=decode(list(out),bytes.fromhex(r["result"][2:]))
    return v[0] if len(v)==1 else list(v)
head=requests.post(RPC,json={"jsonrpc":"2.0","id":1,"method":"eth_getBlockByNumber","params":["latest",False]},timeout=30).json()["result"]
block=int(head["number"],16)
addrs={"RVRSToken":"0x6b50fBE8852E19799563d9EaD550EA44Cb9B7975",
       "RewardClaim":"0x33A4951Cb21f12ea4204EB1ed8AcE6429056162F",
       "RVRSBond":"0xF86Ca8a05C832bDD3aB0cf1dD2EdC07E7b4dc23c"}
RVRS=addrs["RVRSToken"]
USDCe="0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8"
codes={}
for n,a in addrs.items():
    code=requests.post(RPC,json={"jsonrpc":"2.0","id":1,"method":"eth_getCode","params":[a,hex(block)]},timeout=30).json().get("result","0x")
    b=bytes.fromhex(code[2:]) if code and code!="0x" else b""
    codes[n]={"address":a,"size":len(b),"keccak256":"0x"+keccak(b).hex() if b else None}
out={"chain_id":42161,"block":block,"block_hash":head["hash"],"timestamp":int(head["timestamp"],16),
     "timestamp_iso":datetime.datetime.fromtimestamp(int(head["timestamp"],16),datetime.UTC).isoformat(),
     "codes":codes,
     "rvrs_totalSupply":str(call(RVRS,"totalSupply()")),
     "rvrs_symbol":call(RVRS,"symbol()",out=("string",)),
     "rvrs_balance_RewardClaim":str(call(RVRS,"balanceOf(address)",["address"],[addrs["RewardClaim"]])),
     "rvrs_balance_RVRSBond":str(call(RVRS,"balanceOf(address)",["address"],[addrs["RVRSBond"]])),
     "usdce_balance_RVRSBond":str(call(USDCe,"balanceOf(address)",["address"],[addrs["RVRSBond"]])),
     "usdce_balance_RewardClaim":str(call(USDCe,"balanceOf(address)",["address"],[addrs["RewardClaim"]])),
     "note":"Arbitrum sibling deployment has only RVRSToken/RewardClaim/RVRSBond (no ReverseVault/CoffinMakerV2). Dossier/recon audited claim sends only to _user and reward pool is underfunded; RVRSBond holds ~0.98 USDC.e. No same uncapped-harvest caller-fee path exists on Arbitrum."}
json.dump(out,open(os.path.join(HERE,"arbitrum_siblings_live.json"),"w"),indent=1)
print(json.dumps(out,indent=1))
