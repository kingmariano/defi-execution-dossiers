#!/usr/bin/env python3
"""Read-only live state collector for EX-375 (Robinhood Chain 4663) at pinned block 149575963.
Public drpc archive endpoint; no keys.
"""
import json, urllib.request, time, os
from Crypto.Hash import keccak

URL = "https://robinhood.drpc.org"
PIN = 149575963
OUT = os.path.join(os.path.dirname(__file__), "raw_live_state_rh_149575963.json")
F = "0x7807df63d4f31410aE420fD117b805d43CBe3262"
F_B979 = "0xb979e3ee3d959862d1b5d1f8766098e834426f06"
ROUTER_V4 = "0x458B9aD63f1B96A2CCc6a2f0c715cD326352Eac8"
WETH = "0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73"
USDC = "0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168"
VICTIMS = [
    ("0x22D2E5C0e6C8E4524A93Edd1b891829f64B5e7e7", "0x1F380E72C86Cc7E58f60452f215D8C1470b58a55"),
    ("0x244986726BAf02A944Ef7965d0b937F145fE9B65", "0xB2C523cc890Bec1EbEf807Ffc17ee0C49d5c3fA1"),
    ("0x9335390D60Fe3A31413EdAc57bdf7072A2cbf643", "0x583eF05F07d0D28eF7850De08dE0C69Fc7388B70"),
]

def k256(b):
    h = keccak.new(digest_bits=256); h.update(b); return h.digest()
def sel(sig):
    return "0x" + k256(sig.encode())[:4].hex()
def arg(a):
    if isinstance(a, str) and a.startswith("0x") and len(a) == 42:
        return "0" * 24 + a[2:].lower()
    return int(a).to_bytes(32, "big").hex()
def cd(sig, args=()):
    return sel(sig) + "".join(arg(a) for a in args)
def batch(calls):
    out = []
    for i in range(0, len(calls), 3):
        chunk = calls[i:i+3]
        for att in range(8):
            try:
                req = urllib.request.Request(URL, data=json.dumps(chunk).encode(),
                      headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(req, timeout=60) as r:
                    res = json.loads(r.read())
                if isinstance(res, dict):
                    raise Exception(str(res)[:200])
                out += res
                break
            except Exception:
                if att == 7:
                    raise
                time.sleep(0.6 * (att + 1))
        time.sleep(0.05)
    return out

def main():
    reads = []
    def add(method, params, label):
        reads.append({"label": label, "method": method, "params": params})
    add("eth_chainId", [], "chainId")
    add("eth_getBlockByNumber", [hex(PIN), False], "block")
    for name, a in [("factory_7807", F), ("factory_b979", F_B979), ("router_v4_458B", ROUTER_V4), ("weth", WETH), ("usdg", USDC)]:
        add("eth_getCode", [a, hex(PIN)], "code:" + name)
        add("eth_getBalance", [a, hex(PIN)], "eth_balance:" + name)
    add("eth_getBalance", [F, hex(PIN)], "eth_balance:factory_7807_2")
    for i, (tok, holder) in enumerate(VICTIMS):
        for sig, args in [("balanceOf(address)", [holder]),
                          ("allowance(address,address)", [holder, F]),
                          ("symbol()", []), ("decimals()", []), ("totalSupply()", [])]:
            add("eth_call", [{"to": tok, "data": cd(sig, args)}, hex(PIN)], f"victim{i}:{sig}")
    # Re-read factory code at pin for hash/size
    add("eth_call", [{"to": F, "data": cd("creatorOf(address)", ["0x0000000000000000000000000000000000000001"])}, hex(PIN)], "factory.creatorOf(dummy)")
    # fallback quote oracle from dossier lineage
    add("eth_call", [{"to": "0x6b296D818dA020EFAD9BD87AAB8e8131AF397058", "data": cd("latestAnswer()")}, hex(PIN)], "flowpad_oracle.latestAnswer")
    # execute
    calls = [{"jsonrpc": "2.0", "id": i + 1, "method": r["method"], "params": r["params"]} for i, r in enumerate(reads)]
    res = batch(calls)
    by = {x["id"]: x for x in res}
    out = {"chain_id": 4663, "pinned_block": PIN, "rpc": "robinhood.drpc.org archive (no key)", "reads": []}
    for i, r in enumerate(reads):
        x = by.get(i + 1, {})
        out["reads"].append({"label": r["label"], "method": r["method"], "params": r["params"],
                             "result": x.get("result"), "error": x.get("error")})
    # derived values
    derived = {}
    for r in out["reads"]:
        if r["label"] == "block" and isinstance(r["result"], dict):
            b = r["result"]
            derived["block_hash"] = b["hash"]; derived["block_timestamp"] = int(b["timestamp"], 16)
            derived["base_fee_per_gas"] = int(b["baseFeePerGas"], 16)
        elif r["label"].startswith("code:"):
            c = r["result"] or "0x"
            derived[r["label"]] = {"bytes": (len(c) - 2) // 2,
                                   "keccak": "0x" + k256(bytes.fromhex(c[2:])).hex() if len(c) > 2 else None}
        elif r["label"].startswith("eth_balance:"):
            derived[r["label"]] = int(r["result"], 16)
        elif r["label"].endswith(":balanceOf(address)"):
            derived[r["label"]] = int(r["result"], 16)
        elif r["label"].endswith(":allowance(address,address)"):
            derived[r["label"]] = int(r["result"], 16)
    out["derived"] = derived
    with open(OUT, "w") as f:
        json.dump(out, f, indent=1)
    print("wrote", OUT, "reads", len(out["reads"]))

if __name__ == "__main__":
    main()
