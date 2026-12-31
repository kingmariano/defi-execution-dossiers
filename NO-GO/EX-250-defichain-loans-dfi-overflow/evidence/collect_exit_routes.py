#!/usr/bin/env python3
"""Read-only external exit-route checks for EX-250 DeFiChain overflow.
Saves raw evidence to exit_routes_raw.json. No keys/secrets.
"""
import json, os, urllib.request, urllib.error, socket, datetime
OUT = os.path.join(os.path.dirname(__file__), "exit_routes_raw.json")

def get(url, timeout=40, headers=None):
    h = {"accept":"application/json","user-agent":"Mozilla/5.0"}
    if headers: h.update(headers)
    try:
        req = urllib.request.Request(url, headers=h)
        with urllib.request.urlopen(req, timeout=timeout) as r:
            body = r.read().decode(errors="replace")
            try: parsed = json.loads(body)
            except Exception: parsed = body[:2000]
            return {"status": r.status, "body": parsed}
    except urllib.error.HTTPError as e:
        raw = e.read().decode(errors="replace")
        try: body = json.loads(raw)
        except Exception: body = raw[:1000]
        return {"status": e.code, "body": body}
    except Exception as e:
        return {"status": "ERR", "error": str(e)}

def post_rpc(url, method, params, timeout=20):
    try:
        req = urllib.request.Request(url, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),
                                     headers={"content-type":"application/json"})
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return {"status": r.status, "body": json.load(r)}
    except urllib.error.HTTPError as e:
        return {"status": e.code, "body": e.read().decode(errors="replace")[:300]}
    except Exception as e:
        return {"status": "ERR", "error": str(e)[:300]}

def main():
    out = {"collected_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat().replace("+00:00","Z")}
    out["coingecko_prices"] = get("https://api.coingecko.com/api/v3/simple/price?ids=defichain,decentralized-usd,ethereum,bitcoin,polygon-ecosystem-token,tether,usd-coin,dogecoin,litecoin,solana,sui,the-open-network&vs_currencies=usd")
    out["coingecko_defichain_tickers"] = get("https://api.coingecko.com/api/v3/coins/defichain/tickers?page=1&order=volume_desc")
    out["coingecko_dusd_tickers"] = get("https://api.coingecko.com/api/v3/coins/decentralized-usd/tickers?page=1&order=volume_desc")
    # DexScreener DFI pairs summary (only pairs involving DFI)
    ds = get("https://api.dexscreener.com/latest/dex/search?q=DFI")
    pairs = []
    if isinstance(ds.get("body"), dict):
        for p in ds["body"].get("pairs", []) or []:
            if (p.get("baseToken",{}).get("symbol") == "DFI") or (p.get("quoteToken",{}).get("symbol") == "DFI"):
                pairs.append({k: p.get(k) for k in ["chainId","dexId","pairAddress","baseToken","quoteToken","priceUsd","liquidity","volume","pairCreatedAt"]})
    out["dexscreener_dfi_pairs"] = {"status": ds.get("status"), "pairs": pairs}
    # MetaChain EVM RPC endpoints
    out["metachain_endpoints"] = {}
    for u in ["https://dmc.mydefichain.com/mainnet","https://dmc01.mydefichain.com/mainnet","https://1130.rpc.thirdweb.com","https://defimetachain.rpc.thirdweb.com","https://meta.defichain.com"]:
        out["metachain_endpoints"][u] = post_rpc(u, "eth_blockNumber", [], timeout=10)
    # Ethereum Quantum bridge balances
    eth_rpc = "https://ethereum-rpc.publicnode.com"
    def eth_call(method, params):
        return post_rpc(eth_rpc, method, params, timeout=30)
    bridge_proxy = "0x54346d39976629b65ba54eac1c9ef0af3be1921b"
    out["quantum_bridge_ethereum"] = {"bridge_proxy": bridge_proxy, "contracts": {}, "token_balances": {}}
    for name, addr in [("BridgeProxy", bridge_proxy), ("BridgeV1", "0x7bdbd5675bad2653cba9bc0e09564dd8d7b53957"),
                       ("BridgeQueueProxy", "0xba188cdec7b48e6f1079256208b96f067e385ff1"), ("Timelock", "0xbfe4a2126313bcdc44daf3551b9f22ddda02c937")]:
        code = eth_call("eth_getCode", [addr, "latest"])
        bal = eth_call("eth_getBalance", [addr, "latest"])
        out["quantum_bridge_ethereum"]["contracts"][name] = {
            "address": addr, "code_bytes": (len(code.get("body",{}).get("result","0x"))-2)//2 if isinstance(code.get("body"),dict) else None,
            "eth_balance_wei": int(bal.get("body",{}).get("result","0x0"),16) if isinstance(bal.get("body"),dict) else None}
    tokens = {"DFI_ERC20":"0x8fc8f8269ebca376d046ce292dc7eac40c8d358a","WETH":"0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2",
              "USDT":"0xdAC17F958D2ee523a2206206994597C13D831ec7","USDC":"0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48",
              "WBTC":"0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599","EUROC":"0x1aBaEA1f7C830bD89Acc67eC4af516284b1bC33c"}
    for s,a in tokens.items():
        data = "0x70a08231" + bridge_proxy[2:].rjust(64,"0")
        r = eth_call("eth_call", [{"to": a, "data": data}, "latest"])
        val = None
        if isinstance(r.get("body"),dict) and r["body"].get("result"):
            val = int(r["body"]["result"], 16)
        out["quantum_bridge_ethereum"]["token_balances"][s] = {"token": a, "raw": val}
    # Crypto Factor cDFI/USDT pool on Polygon
    out["cdfi_polygon_pool"] = get("https://api.geckoterminal.com/api/v2/networks/polygon_pos/pools/0x3ee99801308c852c79aebf51296e8b7407544f90")
    json.dump(out, open(OUT,"w"), indent=1)
    print("wrote", OUT)
    print("prices", json.dumps(out["coingecko_prices"]["body"])[:400])
    print("defi tickers", len(out["coingecko_defichain_tickers"]["body"].get("tickers",[])) if isinstance(out["coingecko_defichain_tickers"]["body"],dict) else out["coingecko_defichain_tickers"])
    print("dusd tickers", len(out["coingecko_dusd_tickers"]["body"].get("tickers",[])) if isinstance(out["coingecko_dusd_tickers"]["body"],dict) else out["coingecko_dusd_tickers"])

if __name__ == "__main__":
    main()
