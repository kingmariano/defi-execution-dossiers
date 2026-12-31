#!/usr/bin/env python3
"""Fresh read-only TON state fetch for Bagel Finance V2 escrows (tonapi.io).
No signing/broadcasting. Saves raw responses and compares code/data against dossier pin."""
import json, time, urllib.request, os

ROOT = "[local-workspace]"
WORK = ROOT + "/research/campaigns/remaining-defi-categories/waves/wave_23/work/bagel-finance-v2/poc"
OUT = ROOT + "/execution-campaign/reports/EX-156-bagel-finance-v2-escrow-drain/evidence"

def get_json(url):
    last = None
    for attempt in range(8):
        try:
            req = urllib.request.Request(url, headers={"user-agent": "Mozilla/5.0"})
            return json.loads(urllib.request.urlopen(req, timeout=30).read().decode())
        except Exception as e:
            last = e
            time.sleep(1.5 * (attempt + 1))
    raise last

def raw_addr(a):
    return a if ":" in a else None

def main():
    tdi = json.load(open(WORK + "/states_tdi.json"))
    hid = json.load(open(WORK + "/states_hidden.json"))
    allp = {**tdi, **hid}
    head_before = get_json("https://tonapi.io/v2/blockchain/masterchain-head")
    fresh = {}
    for name, v in allp.items():
        addr = v["address"]
        for attempt in range(4):
            try:
                r = get_json("https://tonapi.io/v2/blockchain/accounts/" + addr)
                break
            except Exception as e:
                if attempt == 3: raise
                time.sleep(2)
        fresh[name] = r
        time.sleep(0.7)
    head_after = get_json("https://tonapi.io/v2/blockchain/masterchain-head")
    comparison = {}
    all_same = True
    for name, v in allp.items():
        f = fresh[name]
        same_code = (f.get("code", "").lower() == v.get("code", "").lower())
        same_data = (f.get("data", "").lower() == v.get("data", "").lower())
        same_balance = (int(f.get("balance", 0)) == int(v.get("balance", 0)))
        if not (same_code and same_data):
            all_same = False
        comparison[name] = {
            "address": v["address"],
            "dossier_balance": int(v["balance"]),
            "fresh_balance": int(f.get("balance", 0)),
            "balance_delta": int(f.get("balance", 0)) - int(v["balance"]),
            "same_code": same_code, "same_data": same_data,
            "same_balance": same_balance,
            "fresh_status": f.get("status"),
            "fresh_last_transaction_lt": f.get("last_transaction_lt"),
            "fresh_last_transaction_hash": f.get("last_transaction_hash"),
        }
    out = {
        "head_before": {k: head_before.get(k) for k in ("seqno","gen_utime","root_hash","file_hash","shard")},
        "head_after": {k: head_after.get(k) for k in ("seqno","gen_utime","root_hash","file_hash","shard")},
        "all_code_data_same": all_same,
        "comparison": comparison,
    }
    json.dump(head_before, open(OUT + "/fresh_head_before.json", "w"), indent=1)
    json.dump(head_after, open(OUT + "/fresh_head_after.json", "w"), indent=1)
    json.dump(fresh, open(OUT + "/fresh_states.json", "w"), indent=1)
    json.dump(out, open(OUT + "/fresh_vs_dossier.json", "w"), indent=1)
    print("head_before", out["head_before"])
    print("head_after", out["head_after"])
    print("all_code_data_same", all_same)
    for n, c in comparison.items():
        print(n, "delta", c["balance_delta"], "same_code", c["same_code"], "same_data", c["same_data"], "status", c["fresh_status"])

if __name__ == "__main__": main()
