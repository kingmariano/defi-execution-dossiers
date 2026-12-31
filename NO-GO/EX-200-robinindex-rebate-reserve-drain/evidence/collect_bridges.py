#!/usr/bin/env python3
import json, os, requests, time
OUT=os.path.dirname(os.path.abspath(__file__))
eth_rpc=os.environ.get("RPC_URL")
def ethrpc(m,p): return requests.post(eth_rpc,json={"jsonrpc":"2.0","id":1,"method":m,"params":p},timeout=30).json()
raw={"time_utc":time.strftime("%Y-%m-%dT%H:%M:%SZ",time.gmtime())}
addrs={"delayed_inbox":"0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D",
       "bridge":"0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3",
       "outbox":"0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9",
       "rollup":"0x23A19d23e89166adedbDcB432518AB01e4272D94",
       "l1_gateway_router":"0x6a2E3a1e16FC29f27Ce61429746D558d656975bB",
       "l1_erc20_gateway":"0x85001CC4867C5e1C22dA4B79BB8852B9e2a06da0"}
if eth_rpc:
    b=ethrpc("eth_getBlockByNumber",["latest",False]).get("result",{})
    raw["eth_l1"]={"block":int(b.get("number","0x0"),16),"baseFeePerGas":int(b.get("baseFeePerGas","0x0"),16),"timestamp":int(b.get("timestamp","0x0"),16)}
    raw["l1_code"]={}
    for n,a in addrs.items():
        code=ethrpc("eth_getCode",[a,"latest"]).get("result","0x")
        raw["l1_code"][n]={"address":a,"code_size":(len(code)-2)//2}
raw["across_quotes"]={}
for key,(src,dst,amt) in {
  "eth_to_robinhood_0.01":(1,4663,10**16),
  "eth_to_robinhood_0.0002":(1,4663,2*10**14),
  "robinhood_to_eth_0.0002":(4663,1,2*10**14),
  "robinhood_to_eth_0.01":(4663,1,10**16),
}.items():
    u=f"https://app.across.to/api/suggested-fees?inputToken=0x0000000000000000000000000000000000000000&outputToken=0x0000000000000000000000000000000000000000&originChainId={src}&destinationChainId={dst}&amount={amt}"
    r=requests.get(u,timeout=25)
    try: raw["across_quotes"][key]={"http":r.status_code,"body":r.json()}
    except Exception: raw["across_quotes"][key]={"http":r.status_code,"body":r.text[:1000]}
# Relay quotes raw
raw["relay_quotes"]={}
for key,(src,dst) in {"eth_to_robinhood":(1,4663),"eth_to_zksync":(1,324),"robinhood_to_eth":(4663,1)}.items():
    try:
        r=requests.post("https://api.relay.link/quote",json={"user":"0x000000000000000000000000000000000000bEEF","originChainId":src,"destinationChainId":dst,"originCurrency":"0x0000000000000000000000000000000000000000","destinationCurrency":"0x0000000000000000000000000000000000000000","amount":"10000000000000000","tradeType":"EXACT_INPUT"},timeout=25)
        raw["relay_quotes"][key]={"http":r.status_code,"body":r.json() if r.headers.get("content-type","").startswith("application/json") else r.text[:1000]}
    except Exception as e:
        raw["relay_quotes"][key]={"error":str(e)}
json.dump(raw,open(os.path.join(OUT,"bridges_raw.json"),"w"),indent=2)
def summarize(v):
    if not isinstance(v.get("body"),dict): return v
    b=v["body"]
    return {"http":v["http"],"message":b.get("message") or b.get("error"),"minDeposit":b.get("limits",{}).get("minDeposit") if "limits" in b else None,
            "outputAmount":b.get("outputAmount"),"fee":b.get("totalRelayFee") or b.get("fees"),"fillSec":b.get("estimatedFillTimeSec")}
print(json.dumps({"across":{k:summarize(v) for k,v in raw["across_quotes"].items()},"relay":{k:summarize(v) for k,v in raw["relay_quotes"].items()},"l1":raw.get("l1_code")},indent=2)[:5000])
