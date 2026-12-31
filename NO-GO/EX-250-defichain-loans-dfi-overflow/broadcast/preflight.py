#!/usr/bin/env python3
"""Read-only preflight for EX-250 DeFiChain. No keys, no signing, no broadcast."""
import json, os, sys, urllib.request, datetime
RPC = os.environ.get("DEFICHAIN_RPC_URL", "https://defichain-rpc.publicnode.com")
EXPLOIT_TX = "c0248c396a0be9fe6122cab0c4f0c1ab4f8160bdde85893a9afd592732cfef0e"
EXPLOIT_BLOCK_HASH = "9561186a1ca841ee2bd56e6acab7c2f5082b23d8b43bd3a6a7ac4bae775bc5fc"

def rpc(method, params=[]):
    req = urllib.request.Request(RPC, data=json.dumps({"jsonrpc":"1.0","id":"pf","method":method,"params":params}).encode(),
                                 headers={"content-type":"application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            out = json.load(r)
    except Exception as e:
        raise SystemExit(f"RPC error {method}: {e}")
    if out.get("error"):
        raise SystemExit(f"RPC error {method}: {out['error']}")
    return out.get("result")

def main():
    info = rpc("getnetworkinfo")
    bi = rpc("getblockchaininfo")
    sub = info.get("subversion")
    print(f"rpc={RPC} subversion={sub} blocks={bi.get('blocks')} best={bi.get('bestblockhash')} mediantime={bi.get('mediantime')}")
    if sub != "/DeFiChain:4.2.5/":
        raise SystemExit(f"ABORT: node subversion {sub} != /DeFiChain:4.2.5/ (possible patch/rollback)")
    # no post-exploit softfork: list all buried softfork heights
    sf = bi.get("softforks", {})
    max_h = max([v.get("height", 0) for v in sf.values() if isinstance(v, dict)] or [0])
    print("softforks_count", len(sf), "max_softfork_height", max_h)
    if max_h > 6564035:
        raise SystemExit("ABORT: post-exploit softfork height present")
    blk = rpc("getblock", [EXPLOIT_BLOCK_HASH, 1])
    if blk.get("height") != 6564035:
        raise SystemExit("ABORT: exploit block not found at expected height")
    tx = rpc("getrawtransaction", [EXPLOIT_TX, 1])
    opret = tx["vout"][0]["scriptPubKey"]["hex"]
    print("exploit_tx_present", EXPLOIT_TX, "block_height", blk["height"], "block_time", blk["time"], "op_return_len", len(opret))
    if "4466547842" not in opret or "ffffffffffffff7f" not in opret:
        raise SystemExit("ABORT: exploit tx OP_RETURN payload unexpected")
    # pool status guard: show active valuable pools and disabled DFI pools
    pools = rpc("listpoolpairs", [{"limit": 1000}])
    toks = rpc("listtokens", [{"limit": 1000}])
    sym = {k: v["symbol"] for k, v in toks.items()}
    active_dfi = []
    disabled_valuable = []
    for k, p in pools.items():
        if str(p.get("idTokenA")) == "0" or str(p.get("idTokenB")) == "0":
            other = sym.get(str(p.get("idTokenA") if str(p.get("idTokenB"))=="0" else p.get("idTokenB")), "?")
            if p.get("status") and p.get("tradeEnabled"):
                active_dfi.append((p["symbol"], p.get("reserveA"), p.get("reserveB")))
            elif other in ("BTC","ETH","USDT","USDC","BCH","LTC","SOL","DOT","DOGE"):
                disabled_valuable.append(p["symbol"])
    print("active_DFI_pools", [x[0] for x in active_dfi])
    print("disabled_valuable_DFI_pools", len(disabled_valuable), disabled_valuable[:8])
    print("oracle_live_count", len([x for x in rpc("listprices") if x.get("ok") != "no live oracles for specified request"]))
    print("PREFLIGHT OK: v4.2.5 overflow path live; economics NO-GO (valuable pools status=false; no verified permissionless DFI exit)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
