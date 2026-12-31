#!/usr/bin/env python3
"""Fetch live off-chain quotes (DefiLlama prices, LI.FI bridge quotes) for EX-424. No secrets."""
import json, urllib.request, urllib.error, urllib.parse, os, datetime

BASE = os.path.dirname(os.path.abspath(__file__))

import time
def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", "Accept": "application/json"})
    last = None
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=40) as r:
                return {"url": url, "status": r.status, "body": json.load(r)}
        except urllib.error.HTTPError as e:
            try:
                body = json.loads(e.read().decode())
            except Exception:
                body = None
            last = {"url": url, "status": e.code, "error": str(e), "body": body}
        except Exception as e:
            last = {"url": url, "error": str(e)}
        time.sleep(3 + attempt * 3)
    return last

prices = get("https://coins.llama.fi/prices/current/coingecko:klay-token,coingecko:kaia,coingecko:ethereum,coingecko:tether")
json.dump({"fetched_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(), "raw": prices},
          open(os.path.join(BASE, "prices.json"), "w"), indent=1)

E = "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE"
KUSDT = "0xd077a400968890eacc75cdc901f0356c943e4fdb"
ADDR = "0x1111111111111111111111111111111111111111"
def lifi(from_chain, to_chain, from_token, to_token, amount):
    return "https://li.quest/v1/quote?" + urllib.parse.urlencode({
        "fromChain": from_chain, "toChain": to_chain,
        "fromToken": from_token, "toToken": to_token,
        "fromAmount": amount, "fromAddress": ADDR, "slippage": 0.01})

routes = {
    "eth_to_kaia_0.01_ETH_native_expected_fail": get(lifi(1, 8217, E, E, "10000000000000000")),
    "eth_to_kaia_0.005_ETH_kaia_USDT_layerswap": get(lifi(1, 8217, E, KUSDT, "5000000000000000")),
    "eth_to_kaia_0.001_ETH_kaia_USDT_layerswap": get(lifi(1, 8217, E, KUSDT, "1000000000000000")),
    "kaia_to_eth_5_KLAY_gaszip": get(lifi(8217, 1, E, E, "5000000000000000000")),
    "kaia_to_eth_16.731723153328004204_KLAY_gaszip": get(lifi(8217, 1, E, E, "16731723153328004204")),
}
json.dump({"fetched_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
           "note": "LI.FI quote JSON requests; fromAddress placeholder 0x1111... not a key",
           "routes": routes}, open(os.path.join(BASE, "bridge_routes.json"), "w"), indent=1)
print("done")
