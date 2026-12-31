#!/usr/bin/env python3
"""Recompute clamp-branch economics from fresh pinned state (read-only eth_calls)."""
import json, urllib.request
from eth_abi import encode, decode
from eth_utils import keccak

RPC = "https://rpc.shibarium.shib.io"
PIN = 20462624
MGR = "0xc4d1a89d5BCC5A13c59fe2f3820E20B4f5d3095e"
FORMULA = "0xee30d66bd10c4a7077baaceb18a4cfd552b282e0"
MAX_POOL = 2500 * 10**18
FEE = 10**16
LP_SUPPLY = 200_000_000 * 10**18
TRADING = 800_000_000 * 10**18
GAS_PRICE = 1_500_000_015  # live eth_gasPrice at pin

_calls = []
def rpc(m, p):
    req = urllib.request.Request(RPC, data=json.dumps({"jsonrpc":"2.0","id":len(_calls)+1,"method":m,"params":p}).encode(),
        headers={"content-type":"application/json","user-agent":"Mozilla/5.0"})
    raw = urllib.request.urlopen(req, timeout=60).read().decode()
    _calls.append({"req":{"method":m,"params":p},"raw":raw})
    d = json.loads(raw)
    if "error" in d: raise RuntimeError(d["error"])
    return d["result"]

def sel(s): return keccak(text=s)[:4].hex()
def call_int(to, sig, in_types, args):
    data = "0x" + sel(sig) + encode(in_types, args).hex()
    r = rpc("eth_call", [{"to":to,"data":data}, hex(PIN)])
    return int(r, 16)

def main():
    st = json.load(open("execution-campaign/reports/EX-157-bondle-clamp-undercharge/evidence/live_state.json"))
    results = []
    for t in st["tokens"]:
        info = t.get("tokens")
        if not info or info["isListed"] or int(info["tokenbalance"]) == 0:
            continue
        tok = t["address"]; tb = int(info["tokenbalance"]); b = int(info["ethBalance"])
        supply = TRADING - tb
        remaining = MAX_POOL - b
        row = {"index": t["index"], "symbol": t["symbol"], "token": tok,
               "tokenbalance": str(tb), "ethBalance": str(b), "supply": str(supply)}
        if remaining <= 0:
            row["skipped"] = "max_pool_reached"; results.append(row); continue
        maxV = remaining * 10**18 // (10**18 - FEE)
        p_ef = maxV - maxV * FEE // 10**18
        k = call_int(FORMULA, "computeMintingAmountFromPrice(uint256,uint256,uint256)",
                     ["uint256","uint256","uint256"], [b, supply, p_ef])
        row["maxV_wei"] = str(maxV)
        row["mint_amount_from_price_k"] = str(k)
        row["clamp_branch"] = k > tb
        if k <= tb:
            row["skipped"] = "no_clamp"; results.append(row); continue
        P = call_int(FORMULA, "computePriceForMinting(uint256,uint256,uint256)",
                     ["uint256","uint256","uint256"], [b, supply, tb])
        fee = P * FEE // 10**18
        actual = P + fee
        E = (b + P) * 95 // 100
        aeff = tb * 997 // 1000
        out = E * aeff // (LP_SUPPLY + aeff)
        gross_profit = out - actual
        gas_est_wei = 2_900_000 * GAS_PRICE  # buy + approve + swap rough, exact from fork
        net = gross_profit - gas_est_wei
        row.update({
            "P_bug_wei": str(P), "fee_wei": str(fee), "actual_cost_wei": str(actual),
            "P_true_formula_wei_note": "b*((s+k)/s)^(1/r)-b",
            "pair_eth_after_migration_E_wei": str(E),
            "predicted_swap_out_wei": str(out),
            "gross_profit_wei": str(gross_profit),
            "gas_est_at_live_gasprice_wei": str(gas_est_wei),
            "net_est_wei": str(net),
            "net_est_BONE": net / 1e18,
        })
        results.append(row)
    total_net = sum(int(r.get("net_est_wei", 0)) for r in results)
    total_gross = sum(int(r.get("gross_profit_wei", 0)) for r in results)
    positive = [r for r in results if int(r.get("net_est_wei", 0)) > 0]
    out = {
        "pinned_block": PIN, "gas_price_wei": GAS_PRICE,
        "total_active_unlisted": len([t for t in st["tokens"] if t.get("tokens") and not t["tokens"]["isListed"] and int(t["tokens"]["tokenbalance"]) > 0]),
        "clamp_profitable_positive_count": len(positive),
        "positive_symbols": [r["symbol"] for r in positive],
        "total_gross_wei": str(total_gross), "total_net_est_wei": str(total_net),
        "total_gross_BONE": total_gross / 1e18, "total_net_est_BONE": total_net / 1e18,
        "results": results,
    }
    json.dump(out, open("execution-campaign/reports/EX-157-bondle-clamp-undercharge/evidence/live_math.json", "w"), indent=1)
    json.dump(_calls, open("execution-campaign/reports/EX-157-bondle-clamp-undercharge/evidence/live_math_rpc.json", "w"), indent=1)
    print("active", out["total_active_unlisted"], "positive", len(positive), out["positive_symbols"])
    print("total gross BONE", out["total_gross_BONE"], "total net est BONE", out["total_net_est_BONE"])
    for r in results:
        if "gross_profit_wei" in r:
            print(f"{r['symbol']:15s} b={int(r['ethBalance'])/1e18:9.4f} P={int(r['P_bug_wei'])/1e18:9.4f} gross={int(r['gross_profit_wei'])/1e18:9.4f} net_est={r['net_est_BONE']:9.4f}")
        else:
            print(f"{r['symbol']:15s} skipped={r.get('skipped')}")

if __name__ == "__main__": main()
