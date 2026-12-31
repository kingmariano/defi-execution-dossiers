#!/usr/bin/env python3
"""Fetch live off-chain quotes (DefiLlama prices, LI.FI bridge quotes, DexScreener pairs) for EX-423.
Saves raw responses. No secrets."""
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

prices = get("https://coins.llama.fi/prices/current/coingecko:binancecoin,coingecko:tether,coingecko:ethereum,coingecko:usd-coin")
json.dump({"fetched_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(), "raw": prices},
          open(os.path.join(BASE, "prices.json"), "w"), indent=1)

E = "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE"
USDT = "0x55d398326f99059fF775485246999027B3197955"
ADDR = "0x1111111111111111111111111111111111111111"
def lifi(from_chain, to_chain, from_token, to_token, amount):
    return "https://li.quest/v1/quote?" + urllib.parse.urlencode({
        "fromChain": from_chain, "toChain": to_chain,
        "fromToken": from_token, "toToken": to_token,
        "fromAmount": amount, "fromAddress": ADDR, "slippage": 0.01})

routes = {
    "eth_to_bsc_0.001_ETH_native": get(lifi(1, 56, E, E, "1000000000000000")),
    "eth_to_bsc_0.005_ETH_native": get(lifi(1, 56, E, E, "5000000000000000")),
    "bsc_to_eth_0.032_USDT_expected_below_min": get(lifi(56, 1, USDT, E, "32012000000000000")),
    "bsc_to_eth_1_USDT": get(lifi(56, 1, USDT, E, "1000000000000000000")),
}
json.dump({"fetched_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
           "note": "LI.FI quote JSON requests; fromAddress placeholder 0x1111... not a key",
           "routes": routes}, open(os.path.join(BASE, "bridge_routes.json"), "w"), indent=1)

dex = {"jade_token_bsc": get("https://api.dexscreener.com/latest/dex/tokens/0x7ad7242A99F21aa543F9650A56D141C57e4F6081")}
json.dump({"fetched_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(), "raw": dex},
          open(os.path.join(BASE, "dexscreener_jade.json"), "w"), indent=1)

# Avalanche sibling live read
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rpclib import RPC, sel, addrword
try:
    av = RPC("https://avalanche-c-chain-rpc.publicnode.com")
    blk = av.call("eth_getBlockByNumber", ["latest", False])
    USDC = "0xB97EF9Ef8734C71904D8002F8b6Bc66Dd9c48a6E"
    sib = "0xaeA6B4AAd5e315a40aFD77a1F794F61161499Fa5"
    bal = av.call("eth_call", [{"to": USDC, "data": "0x"+sel("balanceOf(address)")+addrword(sib)}, "latest"])
    gp = av.call("eth_gasPrice", [])
    json.dump({"chain": "avalanche", "block": {"number": int(blk["number"],16), "hash": blk["hash"], "timestamp": int(blk["timestamp"],16)},
               "gasPrice_wei": int(gp,16), "sibling_JadeRedeem": sib, "USDC_balance_units6": int(bal,16), "usd": int(bal,16)/1e6,
               "usdc_contract": USDC}, open(os.path.join(BASE, "sibling_avax_state.json"), "w"), indent=1)
except Exception as e:
    json.dump({"error": str(e)}, open(os.path.join(BASE, "sibling_avax_state.json"), "w"), indent=1)
print("done")
