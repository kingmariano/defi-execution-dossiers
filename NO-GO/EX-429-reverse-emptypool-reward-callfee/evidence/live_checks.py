#!/usr/bin/env python3
"""Read-only live-state / halted-chain proof for EX-429 Reverse on Harmony (chain 1666600000).
Pin = reachable tip block 93,624,315 (final Harmony shard-0 block). No signing/broadcast."""
import json, os, time, datetime, requests
from eth_utils import keccak
from eth_abi import encode as abi_encode, decode as abi_decode

OUT = os.path.dirname(os.path.abspath(__file__))
RPCS = ["https://api.harmony.one", "https://harmony-0.drpc.org"]
raw = []
def rpc(method, params, tag=None, url=None):
    payload = {"jsonrpc":"2.0","id":len(raw)+1,"method":method,"params":params}
    urls = [url] if url else RPCS
    last=None
    for u in urls:
        for attempt in range(3):
            try:
                r=requests.post(u,json=payload,timeout=30)
                if r.status_code in (403,429,500,502,503,504):
                    last=f"HTTP {r.status_code}"; time.sleep(1); continue
                r.raise_for_status(); resp=r.json()
                raw.append({"tag":tag,"url":u,"request":payload,"response":resp})
                return resp.get("result"), resp.get("error"), u
            except Exception as e:
                last=str(e); time.sleep(1)
    raise RuntimeError(f"{method} failed: {last}")

SEL=lambda sig: keccak(text=sig)[:4]
def call(to, sig, types=(), args=(), out=(), block="latest", tag=None):
    data="0x"+(SEL(sig)+(abi_encode(list(types),list(args)) if types else b"")).hex()
    res,err,u=rpc("eth_call",[{"to":to,"data":data}, block if isinstance(block,str) else hex(block)],tag or sig)
    if err: return {"ok":False,"error":err}
    try:
        vals=abi_decode(list(out),bytes.fromhex(res[2:])) if out else ()
        v=vals[0] if len(vals)==1 else (list(vals) if vals else res)
        return {"ok":True,"value":v,"raw":res}
    except Exception as e:
        return {"ok":True,"raw":res,"decode_error":str(e)}

ADDR = {
 "ReverseVault": "0x9a50FBc4914D920Dc54aF3B4AD4Ee38F7F72b9Ae",
 "CoffinMakerV2": "0xa385399b4De3B5F01A31b0e753F32E18e526dB8f",
 "T2": "0x5A24e33c1F3Ac55B96F818D40d0Ad97F71b42658",
 "Reverseum": "0xB6901a6A14417B0DaA37380770BF0C9bd16EfD5D",
 "Pair_T2_WONE": "0x006d392B015D154F6580f68d659f803F0D22BcEE",
 "Pair_UST_T2": "0x513568F49e384811d7cf7E6de4DAa4dDC3c4a779",
 "WONE": "0xcF664087a5bB0237a0BAd6742852ec6c8d69A27a",
 "UST": "0x224e64ec1BDce3870a6a6c777eDd450454068FEC",
 "Pair_WONE_1USDC": "0xbf255d8c30dbab84ea42110ea7dc870f01c0013a",
 "Pair_UST_WONE_official": "0x61356c852632813f3d71d57559b06cdff70e538b",
 "UnknownPair_4dab": "0x4dab5e7bba2f14295b35792c0b01488af6d0c57a",
}

out={"generated_at":datetime.datetime.now(datetime.UTC).isoformat(),"rpcs":RPCS}
chainid,_,u = rpc("eth_chainId",[]); out["chain_id"]=int(chainid,16); out["chain_id_source"]=u
gp,_,_=rpc("eth_gasPrice",[]); out["gas_price_wei"]=int(gp,16)
head,_,u=rpc("eth_getBlockByNumber",["latest",False]); out["latest_block"]={
 "number":int(head["number"],16),"hash":head["hash"],"parentHash":head["parentHash"],
 "timestamp":int(head["timestamp"],16),
 "timestamp_iso":datetime.datetime.fromtimestamp(int(head["timestamp"],16),datetime.UTC).isoformat(),
 "gasLimit":int(head["gasLimit"],16),"rpc":u}
# check next block does not exist, and final several blocks
out["block_after_tip"]=rpc("eth_getBlockByNumber",[hex(out["latest_block"]["number"]+1),False])[0]
out["blocks"]={}
for b in [0, 93624315, 93624314, 93624313, 93624300]:
    r,err,u=rpc("eth_getBlockByNumber",[hex(b),False],f"block-{b}")
    out["blocks"][str(b)] = None if not r else {
        "number":int(r["number"],16),"hash":r["hash"],"parentHash":r["parentHash"],
        "timestamp":int(r["timestamp"],16),
        "timestamp_iso":datetime.datetime.fromtimestamp(int(r["timestamp"],16),datetime.UTC).isoformat(),
        "gasLimit":int(r["gasLimit"],16)}
# both RPC tips
out["tip_check"]={}
for u0 in RPCS:
    r,err,u1=rpc("eth_blockNumber",[],tag="tip",url=u0)
    out["tip_check"][u0]={"raw":r,"decoded":int(r,16) if r else None,"error":err}
out["peerCount"]=rpc("net_peerCount",[])[0]
out["syncing"]=rpc("eth_syncing",[])[0]

# codes
codes={}
for name,addr in ADDR.items():
    c,err,u=rpc("eth_getCode",[addr,hex(out["latest_block"]["number"])],f"code-{name}")
    b=bytes.fromhex(c[2:]) if c and c!="0x" else b""
    codes[name]={"address":addr,"size":len(b),"keccak256":"0x"+keccak(b).hex() if b else None}
out["codes"]=codes

# state reads
vault={}
for sig,outs in [("token()",["address"]),("masterchef()",["address"]),("treasury()",["address"]),
                  ("totalShares()",["uint256"]),("balanceOf()",["uint256"]),("performanceFee()",["uint256"]),
                  ("callFee()",["uint256"]),("paused()",["bool"]),("totalBalance()",["uint256"])]:
    vault[sig]=call(ADDR["ReverseVault"],sig,out=outs)
# try available()
vault["available()"]=call(ADDR["ReverseVault"],"available()",out=["uint256"])
out["vault"]=vault

mc={}
for sig,outs,types,args in [
    ("rewardToken()",["address"],[],[]),
    ("fund()",["address"],[],[]),
    ("dev_fund()",["address"],[],[]),
    ("marketing_fund()",["address"],[],[]),
    ("rewardPerSecond()",["uint256"],[],[]),
    ("totalAllocPoint()",["uint256"],[],[]),
    ("endTime()",["uint256"],[],[]),
    ("startTime()",["uint256"],[],[]),
    ("poolInfo(uint256)",["address","uint256","uint256","uint256"],["uint256"],[0]),
    ("poolInfo(uint256)",["address","uint256","uint256","uint256"],["uint256"],[1]),
    ("poolLength()",["uint256"],[],[]),
    ("totalSupply()",["uint256"],[],[]),
]:
    mc[sig+str(args)]=call(ADDR["CoffinMakerV2"],sig,types,args,outs)
out["masterchef"]=mc

tok={}
for name in ("T2","WONE","UST"):
    tok[name]={
      "totalSupply":call(ADDR[name],"totalSupply()",out=["uint256"]),
      "decimals":call(ADDR[name],"decimals()",out=["uint8"]),
      "balanceOf_vault":call(ADDR[name],"balanceOf(address)",["address"],[ADDR["ReverseVault"]],["uint256"]),
      "balanceOf_masterchef":call(ADDR[name],"balanceOf(address)",["address"],[ADDR["CoffinMakerV2"]],["uint256"]),
      "balanceOf_pair_t2wone":call(ADDR[name],"balanceOf(address)",["address"],[ADDR["Pair_T2_WONE"]],["uint256"]),
      "balanceOf_pair_ustt2":call(ADDR[name],"balanceOf(address)",["address"],[ADDR["Pair_UST_T2"]],["uint256"]),
    }
out["tokens"]=tok

pairs={}
for name in ("Pair_T2_WONE","Pair_UST_T2","Pair_WONE_1USDC","Pair_UST_WONE_official","UnknownPair_4dab"):
    d={}
    d["token0"]=call(ADDR[name],"token0()",out=["address"])
    d["token1"]=call(ADDR[name],"token1()",out=["address"])
    d["getReserves"]=call(ADDR[name],"getReserves()",out=["uint112","uint112","uint32"])
    d["totalSupply"]=call(ADDR[name],"totalSupply()",out=["uint256"])
    d["balanceOf_Reverseum"]=call(ADDR[name],"balanceOf(address)",["address"],[ADDR["Reverseum"]],["uint256"])
    pairs[name]=d
out["pairs"]=pairs

# simulate earn() eth_call from EOA and from contract; and balance/state
out["sim_earn_from_eoa"]=call(ADDR["ReverseVault"],"earn()",block=hex(out["latest_block"]["number"]),tag="earn_static",out=[])
# note eth_call uses latest state; "from" not set -> default zero address; need explicit from param. Redo raw rpc with from.
def call_from(to,sig,frm,block):
    data="0x"+SEL(sig).hex()
    return rpc("eth_call",[{"from":frm,"to":to,"data":data},hex(block)],tag=f"{sig}_from_{frm[:6]}")
eoa_res=rpc("eth_call",[{"from":"0x000000000000000000000000000000000000bEEF","to":ADDR["ReverseVault"],"data":"0x"+SEL("earn()").hex()},"0x59497fb"],tag="earn_eoa")[0:2]
out["sim_earn_eoa"]={"result":eoa_res[0],"error":eoa_res[1]}
# from a contract address with code? use T2 token address as sender
cres=rpc("eth_call",[{"from":ADDR["T2"],"to":ADDR["ReverseVault"],"data":"0x"+SEL("earn()").hex()},"0x59497fb"],tag="earn_contract")[0:2]
out["sim_earn_contract"]={"result":cres[0],"error":cres[1]}

# save
with open(os.path.join(OUT,"live_state_harmony_raw.json"),"w") as f:
    json.dump({"result":out,"rpc_log":raw},f,indent=1)
with open(os.path.join(OUT,"live_state_harmony_decoded.json"),"w") as f:
    json.dump(out,f,indent=1)
print(json.dumps({k:out[k] for k in ["chain_id","gas_price_wei","latest_block","tip_check","block_after_tip","peerCount","syncing"]},indent=1))
print("codes",json.dumps(codes,indent=1))
print("vault",json.dumps(vault,indent=1))
print("masterchef",json.dumps(mc,indent=1))
print("tokens",json.dumps(tok,indent=1))
print("pairs",json.dumps(pairs,indent=1))
print("earn eoa",out["sim_earn_eoa"],"earn contract",out["sim_earn_contract"])
