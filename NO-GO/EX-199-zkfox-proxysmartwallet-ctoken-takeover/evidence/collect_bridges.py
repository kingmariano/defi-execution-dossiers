#!/usr/bin/env python3
import json, os, requests, time
OUT=os.path.dirname(os.path.abspath(__file__))
eth_rpc=os.environ.get("RPC_URL")
def ethrpc(m,p): return requests.post(eth_rpc,json={"jsonrpc":"2.0","id":1,"method":m,"params":p},timeout=30).json()
raw={"time_utc":time.strftime("%Y-%m-%dT%H:%M:%SZ",time.gmtime())}
# canonical zkSync Era L1 contracts
addrs={"zksync_diamond_proxy":"0x32400084c286cf3e17e7b677ea9583e60a000324",
       "l1SharedDefaultBridge":"0x8829ad80e425c646dab305381ff105169feece56",
       "l1Erc20DefaultBridge":"0x57891966931eb4bb6fb81430e6ce0a03aabde063"}
if eth_rpc:
    b=ethrpc("eth_getBlockByNumber",["latest",False]).get("result",{})
    raw["eth_l1"]={"block":int(b.get("number","0x0"),16),"baseFeePerGas":int(b.get("baseFeePerGas","0x0"),16),"timestamp":int(b.get("timestamp","0x0"),16)}
    raw["l1_code"]={}
    for n,a in addrs.items():
        code=ethrpc("eth_getCode",[a,"latest"]).get("result","0x")
        raw["l1_code"][n]={"address":a,"code_size":(len(code)-2)//2}
# Across quotes
raw["across_quotes"]={}
for key,(src,dst,amt) in {
  "eth_to_zksync_0.01":(1,324,10**16),
  "eth_to_zksync_0.0002":(1,324,2*10**14),
  "zksync_to_eth_0.0002":(324,1,2*10**14),
  "zksync_to_eth_0.01":(324,1,10**16),
}.items():
    u=f"https://app.across.to/api/suggested-fees?inputToken=0x0000000000000000000000000000000000000000&outputToken=0x0000000000000000000000000000000000000000&originChainId={src}&destinationChainId={dst}&amount={amt}"
    r=requests.get(u,timeout=25)
    try: raw["across_quotes"][key]={"http":r.status_code,"body":r.json()}
    except Exception: raw["across_quotes"][key]={"http":r.status_code,"body":r.text[:1000]}
json.dump(raw,open(os.path.join(OUT,"bridges_raw.json"),"w"),indent=2)
print(json.dumps({k:({"http":v["http"],"msg":v["body"].get("message") if isinstance(v["body"],dict) else None,"minDeposit":v["body"].get("limits",{}).get("minDeposit") if isinstance(v["body"],dict) else None,"outputAmount":v["body"].get("outputAmount") if isinstance(v["body"],dict) else None,"fee":v["body"].get("totalRelayFee") if isinstance(v["body"],dict) else None}) for k,v in raw["across_quotes"].items()},indent=2))
print("l1",raw.get("l1_code"))
