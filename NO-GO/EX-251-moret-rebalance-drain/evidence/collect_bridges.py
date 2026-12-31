#!/usr/bin/env python3
"""Read-only bridge quote collector for EX-251. Saves raw quotes to bridges_raw.json."""
import json, os, urllib.request, urllib.error, datetime
OUT = os.path.join(os.path.dirname(__file__), "bridges_raw.json")
USER = "0x000000000000000000000000000000000000bEEF"
ETH = "0x0000000000000000000000000000000000000000"
POLY_USDC = "0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174"
ETH_USDC = "0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48"

def post_json(url, payload, timeout=40):
    req = urllib.request.Request(url, data=json.dumps(payload).encode(),
                                 headers={"content-type":"application/json","user-agent":"Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return {"status": r.status, "body": json.load(r)}
    except urllib.error.HTTPError as e:
        raw = e.read().decode(errors="replace")
        try: body = json.loads(raw)
        except Exception: body = raw[:500]
        return {"status": e.code, "body": body}
    except Exception as e:
        return {"status": "ERR", "body": str(e)}

def get_json(url, timeout=40):
    req = urllib.request.Request(url, headers={"accept":"application/json","user-agent":"Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return {"status": r.status, "body": json.load(r)}
    except urllib.error.HTTPError as e:
        raw = e.read().decode(errors="replace")
        try: body = json.loads(raw)
        except Exception: body = raw[:500]
        return {"status": e.code, "body": body}
    except Exception as e:
        return {"status": "ERR", "body": str(e)}

def relay_quote(src, dst, amt, ocur=ETH, dcur=ETH):
    return post_json("https://api.relay.link/quote", {
        "user": USER, "originChainId": src, "destinationChainId": dst,
        "originCurrency": ocur, "destinationCurrency": dcur,
        "amount": str(amt), "tradeType": "EXACT_INPUT"})

def summarize_quote(r):
    if r.get("status") != 200 or not isinstance(r.get("body"), dict):
        return {"status": r.get("status"), "error": r.get("body")}
    b = r["body"]
    d = b.get("details", {})
    return {
        "status": r["status"],
        "requestId": b.get("requestId"),
        "timeEstimate": b.get("timeEstimate"),
        "in": {k: d.get("currencyIn", {}).get(k) for k in ["amount","amountFormatted","amountUsd"]},
        "out": {k: d.get("currencyOut", {}).get(k) for k in ["amount","amountFormatted","amountUsd"]},
        "totalImpact": d.get("totalImpact"),
        "slippageTolerance": d.get("slippageTolerance"),
    }

def main():
    out = {"collected_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat().replace("+00:00","Z"), "quotes": {}}
    for amt in [1000000, 50000000000000, 200000000000000, 1000000000000000, 10000000000000000]:
        r = relay_quote(1, 137, amt)
        key = f"relay_1_to_137_ETH_{amt}"
        out["quotes"][key] = {"summary": summarize_quote(r), "raw": r}
    for amt in [47713, 50000, 1000000]:
        r = relay_quote(137, 1, amt, POLY_USDC, ETH_USDC)
        key = f"relay_137_to_1_USDCe_{amt}"
        out["quotes"][key] = {"summary": summarize_quote(r), "raw": r}
    for src, dst, label in [(137,1,"usdc_137_to_1"),(1,137,"eth_1_to_137")]:
        u = f"https://app.across.to/api/suggested-fees?inputToken={POLY_USDC if src==137 else ETH}&outputToken={ETH_USDC if dst==1 else ETH}&originChainId={src}&destinationChainId={dst}&amount=50000"
        out["quotes"][f"across_{label}_50000"] = get_json(u)
    # canonical Polygon PoS bridge root contracts on Ethereum
    rpc = "https://ethereum-rpc.publicnode.com"
    def eth_call(method, params):
        req = urllib.request.Request(rpc, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),
                                     headers={"content-type":"application/json"})
        with urllib.request.urlopen(req, timeout=40) as r:
            return json.load(r)
    out["polygon_pos_root_contracts"] = {}
    for name, addr in [("RootChainManagerProxy","0xA0c68C638235ee32657e8f720a23ceC1bFc77C77"),
                       ("RootChainProxy","0x86E4Dc95c7FBdBf52e33D563BbDB00823894C287"),
                       ("DepositManagerProxy","0x401F6c983eA34274ec46f84D70b31C151321188b")]:
        code = eth_call("eth_getCode",[addr,"latest"]).get("result","0x")
        out["polygon_pos_root_contracts"][name] = {"address": addr, "code_bytes": (len(code)-2)//2}
    out["lifi_137_to_1_note"] = "LiFi API returned HTTP 1005 rate-limit on retry; first call earlier returned a Squid route for 0.05 USDC.e->USDC but raw body was not captured; canonical Polygon PoS bridge remains available with checkpoint exit delay + L1 gas."
    json.dump(out, open(OUT,"w"), indent=1)
    for k,v in out["quotes"].items():
        if isinstance(v,dict) and "summary" in v:
            print(k, json.dumps(v["summary"])[:300])
        else:
            print(k, json.dumps(v)[:200])

if __name__ == "__main__":
    main()
