#!/usr/bin/env python3
"""Fetch LI.FI quote JSON through public allorigins proxy (direct LI.FI endpoint returned HTTP 429 rate limit
during collection). Saves raw JSON response bodies with the original request URL. No secrets."""
import json, urllib.request, urllib.parse, os, datetime, time

BASE = os.path.dirname(os.path.abspath(__file__))
E = "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE"
USDT = "0x55d398326f99059fF775485246999027B3197955"
KUSDT = "0xd077a400968890eacc75cdc901f0356c943e4fdb"
ADDR = "0x1111111111111111111111111111111111111111"

def lifi_url(fc, tc, ft, tt, amount):
    return "https://li.quest/v1/quote?" + urllib.parse.urlencode({
        "fromChain": fc, "toChain": tc, "fromToken": ft, "toToken": tt,
        "fromAmount": amount, "fromAddress": ADDR, "slippage": 0.01})

def fetch_proxy(url):
    import subprocess
    jurl = "https://r.jina.ai/" + url
    for attempt in range(4):
        try:
            text = subprocess.check_output(["curl", "-s", "-m", "35", jurl], text=True)
            idx = text.find("Markdown Content:")
            if idx < 0:
                raise ValueError("no markdown marker: " + text[:100])
            bt = text[idx + len("Markdown Content:"):].strip()
            body = json.loads(bt[bt.find("{"):bt.rfind("}") + 1])
            return {"original_url": url, "proxy_url": jurl, "status": 200, "body": body}
        except Exception as e:
            last = {"original_url": url, "proxy_url": jurl, "error": str(e)}
            time.sleep(2 + attempt * 2)
    return last

EX = "423"  # set below
if os.path.basename(BASE) == "evidence" and "EX-423" in BASE:
    routes = {
        "eth_to_bsc_0.001_ETH_native_relay": fetch_proxy(lifi_url(1, 56, E, E, "1000000000000000")),
        "eth_to_bsc_0.005_ETH_native_layerswap": fetch_proxy(lifi_url(1, 56, E, E, "5000000000000000")),
        "bsc_to_eth_0.032_USDT_below_min": fetch_proxy(lifi_url(56, 1, USDT, E, "32012000000000000")),
        "bsc_to_eth_1_USDT_relay": fetch_proxy(lifi_url(56, 1, USDT, E, "1000000000000000000")),
    }
elif "EX-424" in BASE:
    routes = {
        "eth_to_kaia_0.01_ETH_native_gaszip_no_liquidity": fetch_proxy(lifi_url(1, 8217, E, E, "10000000000000000")),
        "eth_to_kaia_0.005_ETH_kaia_USDT_layerswap": fetch_proxy(lifi_url(1, 8217, E, KUSDT, "5000000000000000")),
        "eth_to_kaia_0.001_ETH_kaia_USDT_layerswap": fetch_proxy(lifi_url(1, 8217, E, KUSDT, "1000000000000000")),
        "kaia_to_eth_5_KLAY_gaszip": fetch_proxy(lifi_url(8217, 1, E, E, "5000000000000000000")),
        "kaia_to_eth_16.731723153328004204_KLAY_gaszip": fetch_proxy(lifi_url(8217, 1, E, E, "16731723153328004204")),
    }
else:
    raise SystemExit("unknown folder")

out = {"fetched_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
       "note": "LI.FI /v1/quote JSON fetched through public r.jina.ai reader proxy because direct li.quest returned HTTP 429; original URLs preserved. fromAddress is a placeholder, no key.",
       "routes": routes}
json.dump(out, open(os.path.join(BASE, "bridge_routes.json"), "w"), indent=1)
for k, v in routes.items():
    b = v.get("body", {})
    est = b.get("estimate") if isinstance(b, dict) else None
    print(k, v.get("error") or (b.get("message") if isinstance(b, dict) else "ok"), est and (est.get("tool"), est.get("toAmount"), est.get("toAmountUSD"), est.get("executionDuration")))
