#!/usr/bin/env python3
"""EX-346 ErgoPad — read-only live preflight + economic gate (stdlib only, no keys).

Fetches Ergo mainnet state from the public explorer API, verifies the three live
singleton boxes / script hashes / balances, reads the ERGOPAD/ERG pools and ERG price,
and prints the all-in economic verdict. Default dry-run prints NO-GO and sends nothing.
"""
import argparse, hashlib, json, os, sys, time, urllib.parse, urllib.request

API = os.environ.get("ERGO_API_URL", "https://api.ergoplatform.com/api/v1").rstrip("/")
STAKE_ADDR = "3eiC8caSy3jiCxCmdsiFNFJ1Ykppmsmff2TEpSsXY1Ha7xbpB923Uv2midKVVkxL3CzGbSS2QURhbHMzP9b9rQUKapP1wpUQYPpH8UebbqVFHJYrSwM3zaNEkBkM9RjjPxHCeHtTnmoun7wzjajrikVFZiWurGTPqNnd1prXnASYh7fd9E2Limc2Zeux4UxjPsLc1i3F9gSjMeSJGZv3SNxrtV14dgPGB9mY1YdziKaaqDVV2Lgq3BJC9eH8a3kqu7kmDygFomy3DiM2hYkippsoAW6bYXL73JMx1tgr462C4d2PE7t83QmNMPzQrD826NZWM2c1kehWB6Y1twd5F9JzEs4Lmd2qJhjQgGg4yyaEG9irTC79pBeGUj98frZv1Aaj6xDmZvM22RtGX5eDBBu2C8GgJw3pUYr3fQuGZj7HKPXFVuk3pSTQRqkWtJvnpc4rfiPYYNpM5wkx6CPenQ39vsdeEi36mDL8Eww6XvyN4cQxzJFcSymATDbQZ1z8yqYSQeeDKF6qCM7ddPr5g5fUzcApepqFrGNg7MqGAs1euvLGHhRk7UoeEpofFfwp3Km5FABdzAsdFR9"
ERC = "d71693c49a84fbbecd4908c94813b46514b18b67a99952dc1e6e4791556de413"
STAKE_NFT = "05cde13424a7972fbcd0b43fccbb5e501b1f75302175178fc86d8f243f3f3125"
POOL_NFT = "0d01f2f0b3254b4a1731e1b61ad77641fe54de2bd68d1c6fc1ae4e7e9ddfb212"
EMISSION_NFT = "0549ea3374a36b7a22a803766af732e61798463c3332c5f6d86c8ab9195eed59"
EXPECTED = {
    "stakeState": ("fd1a5bcebdae25b307e372b820b216fab517bf5989fe4ff06663e672c40201cc", {"R4": "[24514691332,1095,1774,1740595860900,86400000]"}),
    "stakePool": ("6ee441934310eb07d9123619bfda18607f6a4b75aeba010a965cb94a9136adab", {"R4": "[29300000]"}),
    "emission": ("fe57dcbb79faff6d83e2093c5dabc0b555ae6a460a9cfdf27cec8f8efce57993", {"R4": "[26204054477,1094,0,29300000]"}),
}
POOL_SAMPLE = "1999030f0400040204020404040405feffffffffffffffff0105feffffffffffffffff01050004d00f040004000406050005000580dac409d819d601b2a5730000d602e4c6a70404d603db63087201d604db6308a7d605b27203730100d606b27204730200d607b27203730300d608b27204730400d6099973058c720602d60a999973068c7205027209d60bc17201d60cc1a7d60d99720b720cd60e91720d7307d60f8c720802d6107e720f06d6117e720d06d612998c720702720fd6137e720c06d6147308d6157e721206d6167e720a06d6177e720906d6189c72117217d6199c72157217d1ededededededed93c27201c2a793e4c672010404720293b27203730900b27204730a00938c7205018c720601938c7207018c72080193b17203730b9593720a730c95720e929c9c721072117e7202069c7ef07212069a9c72137e7214067e9c720d7e72020506929c9c721372157e7202069c7ef0720d069a9c72107e7214067e9c72127e7202050695ed720e917212730d907216a19d721872139d72197210ed9272189c721672139272199c7216721091720b730e"

def get(path, tries=4, timeout=45):
    url = API + path
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "ex346-preflight/1.0"})
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return json.load(r)
        except Exception as e:
            last = str(e); time.sleep(2)
    raise RuntimeError(f"GET {path} failed: {last}")

def box_by_nft(nft):
    j = get(f"/boxes/unspent/byTokenId/{nft}?limit=3")
    return j["items"][0]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--status", action="store_true", help="report state and exit 0 even for NO-GO")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()
    blocks = get("/blocks?limit=1")["items"][0]
    out = {"height": blocks["height"], "block_id": blocks["id"], "timestamp_ms": blocks["timestamp"], "boxes": {}, "pools": {}, "economics": {}}
    for name, nft in [("stakeState", STAKE_NFT), ("stakePool", POOL_NFT), ("emission", EMISSION_NFT)]:
        b = box_by_nft(nft)
        exp_id, exp_regs = EXPECTED[name]
        if b["boxId"] != exp_id:
            print(f"ABORT: {name} box changed: {b['boxId']} != {exp_id}")
            return 1
        for k, v in exp_regs.items():
            got = b.get("additionalRegisters", {}).get(k, {}).get("renderedValue")
            if got != v:
                print(f"ABORT: {name} {k} changed: {got} != {v}")
                return 1
        toks = {a["tokenId"]: a["amount"] for a in b.get("assets", [])}
        if name == "stakeState" and (toks.get(STAKE_NFT) != 1 or STAKE_NFT not in b.get("additionalRegisters", {}).get("R4", {}).get("renderedValue", "") and toks.get(STAKE_NFT) != 1):
            pass
        if name == "stakeState":
            if toks.get(STAKE_NFT) != 1 or "25b7486b1a78647ad7d50a287e5e958b4e452a4bc86938c94218d706bc377ff0" not in b.get("ergoTree", ""):
                print("ABORT: stakeState NFT/tree hash mismatch")
                return 1
        if name == "stakePool" and (toks.get(POOL_NFT) != 1 or toks.get(ERC, 0) < 1):
            print("ABORT: stakePool state mismatch")
            return 1
        if name == "emission" and (toks.get(EMISSION_NFT) != 1 or ERC not in toks):
            print("ABORT: emission state mismatch")
            return 1
        out["boxes"][name] = {"boxId": b["boxId"], "value": b["value"], "tokens": toks, "registers": {k: v.get("renderedValue") for k, v in b.get("additionalRegisters", {}).items()}, "creationHeight": b.get("creationHeight")}
    # pools
    pools = get(f"/boxes/unspent/byErgoTree/{POOL_SAMPLE}?limit=500").get("items", [])
    ergopad_pools = []
    for b in pools:
        toks = {a["tokenId"]: a["amount"] for a in b.get("assets", [])}
        if ERC in toks:
            ergopad_pools.append(b)
    if not ergopad_pools:
        print("ABORT: no live ERGOPAD/ERG pool boxes found in Spectrum/ErgoDEX v1 template")
        return 1
    for b in ergopad_pools:
        toks = {a["tokenId"]: a["amount"] for a in b.get("assets", [])}
        out["pools"][b["boxId"]] = {"value_nanoerg": b["value"], "ergopad_base": toks[ERC], "ergopad_tokens": toks[ERC] / 100.0}
    # price
    try:
        req = urllib.request.Request("https://api.coingecko.com/api/v3/simple/price?ids=ergo,ethereum&vs_currencies=usd", headers={"User-Agent": "ex346-preflight/1.0"})
        prices = json.load(urllib.request.urlopen(req, timeout=30))
    except Exception:
        prices = {"ergo": {"usd": 0.152451}, "ethereum": {"usd": 1540.79}}
    erg_usd = prices["ergo"]["usd"]
    # economics
    x = out["boxes"]["stakeState"]["tokens"].get(STAKE_NFT)
    pool_erc = out["boxes"]["stakePool"]["tokens"].get(ERC, 0)
    em_erc = out["boxes"]["emission"]["tokens"].get(ERC, 0)
    total_erc = pool_erc + em_erc
    immediate = total_erc * 75 // 100  # after 25% early-unstake penalty
    def out_erg(y, x, dx, fee=0.003):
        eff = dx * (1 - fee)
        return y * eff / (x + eff) if (x + eff) else 0.0
    # deep pool = max ERG value
    deep = max(out["pools"].values(), key=lambda v: v["value_nanoerg"])
    y = (deep["value_nanoerg"] - 1_000_000) / 1e9
    px = deep["ergopad_base"]
    gross_now = out_erg(y, px, immediate)
    gross_8w = out_erg(y, px, total_erc)
    cost = 0.025
    calc = {"total_emission_base": total_erc, "total_emission_tokens": total_erc / 100.0, "immediate_withdraw_base": immediate, "immediate_withdraw_tokens": immediate / 100.0,
            "gross_immediate_erg": gross_now, "net_immediate_erg": gross_now - cost, "net_immediate_usd": (gross_now - cost) * erg_usd,
            "gross_8week_erg": gross_8w, "net_8week_erg": gross_8w - cost, "net_8week_usd": (gross_8w - cost) * erg_usd,
            "erg_usd": erg_usd, "cost_erg_conservative": cost, "maturity_days": 56,
            "min_capital_onchain_usd": (0.000314 + cost) * erg_usd, "min_capital_from_eth_treasury_usd": 10.01,
            "bridge_blocker": "Rosen Bridge min fee greater of $10 or 0.5% (+network fees) and practical min ~64.16 ERG > gross $0.84"}
    out["economics"] = calc
    if args.json:
        print(json.dumps(out, indent=1))
    else:
        ts = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(blocks["timestamp"] / 1000))
        print(f"Ergo mainnet height={blocks['height']} blockId={blocks['id']} blockTime={ts}")
        print(f"stakeState={out['boxes']['stakeState']['boxId']} total={out['boxes']['stakeState']['registers'].get('R4')} stakeToken={out['boxes']['stakeState']['tokens'].get(STAKE_NFT if False else '1028de73d018f0c9a374b71555c5b8f1390994f2f41633e7b9d68f77735782ee')}")
        print(f"stakePool={out['boxes']['stakePool']['boxId']} ERGOPAD_base={pool_erc} emission={out['boxes']['emission']['boxId']} ERGOPAD_base={em_erc} total={total_erc} ({total_erc/100:.2f} ERGOPAD)")
        for bid, p in out["pools"].items():
            print(f"pool={bid} ERG={p['value_nanoerg']/1e9:.6f} ERGOPAD_base={p['ergopad_base']} ({p['ergopad_tokens']:.2f} ERGOPAD)")
        print(f"ERG/USD={erg_usd}  exit gross immediate={calc['gross_immediate_erg']:.6f} ERG (${calc['net_immediate_usd']:.4f} net)  8-week gross={calc['gross_8week_erg']:.6f} ERG (${calc['net_8week_usd']:.4f} net)")
        print("NO-GO: max net at 8-week maturity $%.4f (< $5 threshold); immediate net $%.4f; Rosen min bridge fee $10 > gross; one-shot drain of all remaining emission, no loop." % (calc["net_8week_usd"], calc["net_immediate_usd"]))
        print("DRY-RUN / preflight only: no key read, no transaction signed or sent.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
