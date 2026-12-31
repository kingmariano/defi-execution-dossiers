#!/usr/bin/env python3
"""Scan the Bondle router factory for live WBONE exit pairs and reads reserves."""
import json, urllib.request
from eth_abi import encode, decode
from eth_utils import keccak

RPC = "https://rpc.shibarium.shib.io"
PIN = 20462624
FACTORY = "0xededdbde5ffa62545edf97054edc11013ed72125"
WBONE = "0xc76f4c819d820369fb2d7c1531ab3bb18e6fe8d8"

def batch(payloads):
    req = urllib.request.Request(RPC, data=json.dumps(payloads).encode(),
        headers={"content-type":"application/json","user-agent":"Mozilla/5.0"})
    return json.loads(urllib.request.urlopen(req, timeout=90).read())

def sel(s): return keccak(text=s)[:4].hex()
def cd(sig, types=(), args=()):
    return "0x" + sel(sig) + (encode(types, args).hex() if types else "")

def rpc_one(m, p):
    d = batch([{"jsonrpc":"2.0","id":1,"method":m,"params":p}])[0]
    if "error" in d: raise RuntimeError(d["error"])
    return d["result"]

def main():
    n = int(rpc_one("eth_call", [{"to": FACTORY, "data": cd("allPairsLength()")}, hex(PIN)]), 16)
    pairs = []
    for i in range(0, n, 100):
        reqs = []
        for j in range(i, min(i + 100, n)):
            reqs.append({"jsonrpc":"2.0","id":j,"method":"eth_call",
                         "params":[{"to":FACTORY,"data":cd("allPairs(uint256)", ["uint256"], [j])}, hex(PIN)]})
        for d in batch(reqs):
            if "result" in d:
                pairs.append("0x" + d["result"][-40:])
    print("total pairs", n, "fetched", len(pairs))
    # batch token0/token1
    tok = {}
    for i in range(0, len(pairs), 100):
        chunk = pairs[i:i+100]
        reqs = []
        for idx, p in enumerate(chunk):
            reqs.append({"jsonrpc":"2.0","id":len(reqs),"method":"eth_call",
                         "params":[{"to":p,"data":cd("token0()")}, hex(PIN)]})
            reqs.append({"jsonrpc":"2.0","id":len(reqs),"method":"eth_call",
                         "params":[{"to":p,"data":cd("token1()")}, hex(PIN)]})
        res = {d["id"]: d.get("result") for d in batch(reqs)}
        for idx, p in enumerate(chunk):
            t0 = res.get(idx*2); t1 = res.get(idx*2+1)
            if not t0 or not t1: continue
            t0 = "0x" + t0[-40:]; t1 = "0x" + t1[-40:]
            tok[p] = (t0, t1)
    wbone_pairs = [(p, t0, t1) for p, (t0, t1) in tok.items() if t0.lower() == WBONE.lower() or t1.lower() == WBONE.lower()]
    print("WBONE pairs", len(wbone_pairs))
    rows = []
    for i in range(0, len(wbone_pairs), 100):
        chunk = wbone_pairs[i:i+100]
        reqs = []
        for idx, (p, t0, t1) in enumerate(chunk):
            reqs.append({"jsonrpc":"2.0","id":len(reqs),"method":"eth_call",
                         "params":[{"to":p,"data":cd("getReserves()")}, hex(PIN)]})
        res = {d["id"]: d.get("result") for d in batch(reqs)}
        for idx, (p, t0, t1) in enumerate(chunk):
            r = res.get(idx)
            if not r: continue
            r0, r1, ts = decode(["uint112","uint112","uint32"], bytes.fromhex(r[2:]))
            other = t0 if t1.lower() == WBONE.lower() else t1
            wb_res = r1 if t1.lower() == WBONE.lower() else r0
            oth_res = r0 if t1.lower() == WBONE.lower() else r1
            rows.append({"pair": p, "token0": t0, "token1": t1, "other": other,
                         "reserve0": str(r0), "reserve1": str(r1),
                         "wbone_reserve": str(wb_res), "other_reserve": str(oth_res)})
    # fetch symbol/decimals of other tokens
    others = sorted(set(x["other"] for x in rows))
    meta = {}
    for i in range(0, len(others), 100):
        chunk = others[i:i+100]
        reqs = []
        for o in chunk:
            reqs.append({"jsonrpc":"2.0","id":len(reqs),"method":"eth_call","params":[{"to":o,"data":cd("symbol()")}, hex(PIN)]})
            reqs.append({"jsonrpc":"2.0","id":len(reqs),"method":"eth_call","params":[{"to":o,"data":cd("decimals()")}, hex(PIN)]})
        res = {d["id"]: d.get("result") for d in batch(reqs)}
        for idx, o in enumerate(chunk):
            s = res.get(idx*2); d = res.get(idx*2+1)
            try: sym = decode(["string"], bytes.fromhex(s[2:]))[0]
            except Exception:
                try: sym = bytes.fromhex(s[2:]).rstrip(b"\x00").decode(errors="ignore")
                except Exception: sym = None
            try: dec = int(d, 16)
            except Exception: dec = None
            meta[o] = {"symbol": sym, "decimals": dec}
    for x in rows:
        x["other_meta"] = meta.get(x["other"])
    rows.sort(key=lambda x: int(x["wbone_reserve"]), reverse=True)
    out = {"pinned_block": PIN, "factory": FACTORY, "wbone": WBONE,
           "total_pairs": n, "wbone_pairs": rows}
    json.dump(out, open("execution-campaign/reports/EX-157-bondle-clamp-undercharge/evidence/dex_exit_pairs.json", "w"), indent=1)
    print(json.dumps(rows[:20], indent=1))
    print("--- top with symbol")
    for x in rows[:30]:
        print(x["pair"], x["other_meta"], "wbone", int(x["wbone_reserve"])/1e18, "other", int(x["other_reserve"]) / (10 ** (x["other_meta"]["decimals"] or 18)) if x["other_meta"] else x["other_reserve"])

if __name__ == "__main__": main()
