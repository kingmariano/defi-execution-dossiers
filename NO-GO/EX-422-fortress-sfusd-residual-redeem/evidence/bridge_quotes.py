#!/usr/bin/env python3
import json, os, requests, datetime
OUT=os.path.dirname(os.path.abspath(__file__))
WAVAX="0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7"
AVAX_NATIVE="0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE"
USDCe="0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664"
ETH="0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE"
SAMPLE="0x000000000000000000000000000000000000dEaD"
out={"probed_at_utc":datetime.datetime.utcnow().isoformat()+"Z","quotes":{}}
for label,params in [
 ("eth_to_avax_0.0001eth",{"fromChain":1,"toChain":43114,"fromToken":ETH,"toToken":AVAX_NATIVE,"fromAddress":SAMPLE,"fromAmount":str(10**14)}),
 ("eth_to_avax_0.001eth",{"fromChain":1,"toChain":43114,"fromToken":ETH,"toToken":AVAX_NATIVE,"fromAddress":SAMPLE,"fromAmount":str(10**15)}),
 ("eth_to_avax_0.01eth",{"fromChain":1,"toChain":43114,"fromToken":ETH,"toToken":AVAX_NATIVE,"fromAddress":SAMPLE,"fromAmount":str(10**16)}),
 ("avax_out_0.101194_usdce_to_eth",{"fromChain":43114,"toChain":1,"fromToken":USDCe,"toToken":ETH,"fromAddress":SAMPLE,"fromAmount":"101194"}),
 ("avax_out_0.101194_usdce_to_eth_1usd",{"fromChain":43114,"toChain":1,"fromToken":USDCe,"toToken":ETH,"fromAddress":SAMPLE,"fromAmount":"1000000"}),
 ("avax_native_0.02_to_eth",{"fromChain":43114,"toChain":1,"fromToken":AVAX_NATIVE,"toToken":ETH,"fromAddress":SAMPLE,"fromAmount":"20000000000000000"}),
]:
    r=requests.get("https://li.quest/v1/quote",params=params,timeout=30)
    try: body=r.json()
    except Exception: body={"_text":r.text[:2000]}
    out["quotes"][label]={"params":params,"http_status":r.status_code,"response":body}
open(os.path.join(OUT,"bridge_quotes_fresh.json"),"w").write(json.dumps(out,indent=1))
 # print compact summaries
for label,q in out["quotes"].items():
 b=q["response"]
 if "estimate" in b:
  e=b["estimate"]
  print(label,q["http_status"],b.get("tool"),"toAmount",e.get("toAmount"),"execDur",e.get("executionDuration"),"feesUSD",sum(float(x.get("amountUSD",0) or 0) for x in e.get("feeCosts",[])),"gasUSD",sum(float(x.get("amountUSD",0) or 0) for x in e.get("gasCosts",[])))
 else:
  print(label,q["http_status"],str(b)[:250])
