#!/usr/bin/env python3
"""Fetch read-only Relay quote snapshots for ETH<->Base (no transaction submitted)."""
import json, os, time, urllib.request, urllib.error
OUT=os.path.dirname(os.path.abspath(__file__))
SENDER="0x000000000000000000000000000000000000dEaD"
def quote(orig_chain,dest_chain,amount):
    payload={"user":SENDER,"recipient":SENDER,"originChainId":orig_chain,"destinationChainId":dest_chain,
             "originCurrency":"0x0000000000000000000000000000000000000000",
             "destinationCurrency":"0x0000000000000000000000000000000000000000",
             "amount":str(amount),"tradeType":"EXACT_INPUT"}
    req=urllib.request.Request("https://api.relay.link/quote",data=json.dumps(payload).encode(),
        headers={"Content-Type":"application/json","User-Agent":"Mozilla/5.0"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req,timeout=60) as r:
                body=r.read()
            return json.loads(body)
        except urllib.error.HTTPError as e:
            time.sleep(3*(attempt+1))
            if attempt==3:
                return {"error_http":e.code,"body":e.read().decode("utf-8","replace")[:500]}
        except Exception as e:
            time.sleep(2)
            if attempt==3: return {"error":str(e)}
out={"fetched_at":int(time.time()),"quotes":[]}
for oc,dc,amt in [(1,8453,200_000_000_000_000),(1,8453,500_000_000_000_000),(8453,1,50_000_000_000_000),(8453,1,100_000_000_000_000)]:
    resp=quote(oc,dc,amt)
    d=resp.get("details",{}) if isinstance(resp,dict) else {}
    out["quotes"].append({
        "origin_chain":oc,"dest_chain":dc,"input_wei":str(amt),
        "amountOut":d.get("currencyOut",{}).get("amount"),
        "amountOutFormatted":d.get("currencyOut",{}).get("amountFormatted"),
        "totalImpact":d.get("totalImpact"),
        "fees":resp.get("fees") if isinstance(resp,dict) else None,
        "raw":resp,
    })
    time.sleep(4)
with open(os.path.join(OUT,"bridge_quotes_relay.json"),"w") as f: json.dump(out,f,indent=1)
for q in out["quotes"]:
    print(q["origin_chain"],"->",q["dest_chain"],q["input_wei"],"out",q.get("amountOutFormatted"),"fee_usd",(q.get("fees") or {}).get("relayer",{}).get("amountUsd"),"impact",(q.get("totalImpact") or {}).get("percent"), "err", (q.get("raw") or {}).get("error_http") if isinstance(q.get("raw"),dict) else None)
