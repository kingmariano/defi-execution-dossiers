#!/usr/bin/env python3
"""Read-only DeFiChain mainnet state collector for EX-250.
No keys, no signing, no broadcasts. Saves raw RPC responses to live_state_pinned.json.
"""
import json, os, urllib.request, datetime, time
RPC = os.environ.get("DEFICHAIN_RPC_URL", "https://defichain-rpc.publicnode.com")
OUT = os.path.join(os.path.dirname(__file__), "live_state_pinned.json")
EXPLOIT_TX = "c0248c396a0be9fe6122cab0c4f0c1ab4f8160bdde85893a9afd592732cfef0e"
EXPLOIT_BLOCK_HASH = "9561186a1ca841ee2bd56e6acab7c2f5082b23d8b43bd3a6a7ac4bae775bc5fc"

def rpc(method, params=[]):
    last = None
    for attempt in range(6):
        try:
            req = urllib.request.Request(RPC, data=json.dumps({"jsonrpc":"1.0","id":"ex250","method":method,"params":params}).encode(),
                                         headers={"content-type":"application/json"})
            with urllib.request.urlopen(req, timeout=90) as r:
                out = json.load(r)
            if out.get("error"):
                return {"error": out["error"]}
            return out.get("result")
        except Exception as e:
            last = str(e)
            time.sleep(0.6*(attempt+1))
    return {"error": {"transport": last}}

def main():
    out = {"collected_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat().replace("+00:00","Z"),
           "rpc": RPC + " (public read-only; env name DEFICHAIN_RPC_URL)"}
    # pin exact best block
    best_hash = rpc("getbestblockhash")
    count = rpc("getblockcount")
    header = rpc("getblockheader", [best_hash])
    block = rpc("getblock", [best_hash, 1])
    out["pin"] = {"height": count, "bestblockhash": best_hash, "header": header, "block": block}
    out["getblockchaininfo"] = rpc("getblockchaininfo")
    out["getnetworkinfo"] = rpc("getnetworkinfo")
    out["getloaninfo"] = rpc("getloaninfo")
    out["getburninfo"] = rpc("getburninfo")
    out["listpoolpairs"] = rpc("listpoolpairs", [{"limit": 1000}])
    out["listtokens"] = rpc("listtokens", [{"limit": 1000}])
    out["listprices"] = rpc("listprices")
    out["listloanschemes"] = rpc("listloanschemes")
    out["listcollateraltokens"] = rpc("listcollateraltokens")
    out["listauctions"] = rpc("listauctions")
    out["exploit_tx"] = rpc("getrawtransaction", [EXPLOIT_TX, 1])
    out["exploit_block_hash_6564035"] = rpc("getblockhash", [6564035])
    out["exploit_block"] = rpc("getblock", [EXPLOIT_BLOCK_HASH, 1])
    # raw errors / restricted methods for transparency
    out["restricted_methods"] = {"getaccount": rpc("getaccount", ["df1qel8g4g4f66qxr7cw0t03jkz08cj095vup2jhuy"]),
                                 "testpoolswap": rpc("testpoolswap", [{"from":"df1qqgvcp6hctkgd3rqwvd965kaxm8r72xwfzmfs6n","tokenFrom":"USDT","amount":"10","to":"df1qqgvcp6hctkgd3rqwvd965kaxm8r72xwfzmfs6n","tokenTo":"DFI"},"auto"])}
    json.dump(out, open(OUT,"w"), indent=1)
    print("wrote", OUT, "height", count, "hash", best_hash, "version", out["getnetworkinfo"].get("subversion") if isinstance(out["getnetworkinfo"],dict) else None)

if __name__ == "__main__":
    main()
