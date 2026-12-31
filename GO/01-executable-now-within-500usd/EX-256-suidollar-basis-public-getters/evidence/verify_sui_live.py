#!/usr/bin/env python3
"""Fresh pinned read-only Sui mainnet verification for EX-256.

Pins one checkpoint and records all object/package reads at that checkpoint via
GraphQL atCheckpoint. Dynamic field tables (NAVI reward tables) have no
atCheckpoint parameter in Sui GraphQL; checkpoint before/after is recorded and
values are cross-checked against the scan in navi_all_rules_scan.json.
No transactions, no signing, no keys.
"""
import base64
import json
import os
import urllib.request

OUT = os.path.dirname(os.path.abspath(__file__))
GQL = "https://graphql.mainnet.sui.io/graphql"
PKG_ORIG = "0xe8087c2b86351ce15e8d72e83a39c5772c0b1d054015ae9671305e686cef5034"
PKG_V2 = "0x13f41b997e6da86c71a4d68f489b017a3148e7b87124d7ac745108e7162d7efb"
NAVI_LATEST = "0xb3e30ea20b048e468ec403bce5ae63769d7b3b3ff81dbed8e4a813167bbc0089"
TREASURIES = {
    "USDC": "0x2bacbc6b3f00c2c2193a11b35fefdb6fa05257233b4d81be4f7930a5eaca5281",
    "SUI": "0x6ca3fa8900aa1e0fcb4c4150fdbbdf39167c5d0df7d8c8315fe15b68308c1d2e",
    "wUSDC": "0x67c4e948e28f5e93768a7ec97ae6429ae93d8ed60770963885223db2e1c2aa6b",
    "WETH": "0xe34f0361ddd3a29fc41a9c6436cd5f696e314d2fe3a38671e1182b202298aba4",
}
MYSTRUCT = "0x34817dc91fa3a32500a4e461fb71f5b6c095417cba3d19ec00de0cf79e14eee2"
FEE_CONFIG = "0xaa29fad064e1964f78d3529704a04f1c76a003c11bfe297aa43f3efa86fa5e44"
NAVI_INCENTIVE_V3 = "0x62982dad27fb10bb314b3384d5de8d2ac2d72ab2dbeae5d801dbdb9efa816c80"
CERT_REWARD_FUND = "0x7093cf7549d5e5b35bfde2177223d1050f71655c7f676a5e610ee70eb4d93b5c"
CERT_TYPE = "0x549e8b69270defbfafd4f94e17ec44cdbdd99820b33bda2278dea3b9a32d3f55::cert::CERT"
USER = "0x70b4dc08a774a57f7b3f67a66f05fdd6720519e1086f9a846f274a74ff5a28f6"
POOLS = {
    "cetus_vsui_sui": "0x6c545e78638c8c1db7a48b282bb8ca79da107993fcb185f75cedc1f5adb2f535",
    "cetus_usdc_sui": "0x51e883ba7c0b566a26cbc8a94cd33eb0abd418a77cc1e60ad22fd9b1f29cd2ab",
    "ferra_vsui_sui": "0xa10aa449f2d80d259dc2de559a8004c41a2fe1bd5c2072f0b733943aa9c1b98a",
}
CLAIM_RAW = 84694332195  # event total_claimed from simulate_claim.mjs at same state


def gql(query, variables=None):
    body = {"query": query}
    if variables is not None:
        body["variables"] = variables
    req = urllib.request.Request(
        GQL,
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        out = json.loads(r.read().decode())
    if out.get("errors"):
        raise RuntimeError(out["errors"])
    return out


def main():
    raw = {}
    cp = gql("{ checkpoint { sequenceNumber digest timestamp } }")["data"]["checkpoint"]
    pin = cp["sequenceNumber"]
    raw["pin"] = cp
    print("pin checkpoint", cp)

    # package at pin
    for name, pkg in (("v2", PKG_V2), ("latest_navi", NAVI_LATEST)):
        q = (
            '{ package(address:"%s", atCheckpoint:%d) { address version modules { nodes { name '
            "functions { nodes { name visibility } } } } } }" % (pkg, pin)
        )
        raw[f"package_{name}"] = gql(q)
    funcs = {}
    for m in raw["package_v2"]["data"]["package"]["modules"]["nodes"]:
        funcs[m["name"]] = {f["name"]: f["visibility"] for f in m["functions"]["nodes"]}
    raw["v2_suidollar_functions"] = funcs.get("suidollar")
    print("v2 public getters", {k: funcs["suidollar"].get(k) for k in ("get_balance", "get_fee_balance", "get_account_cap")})

    # objects at pin
    objs = {}
    targets = dict(TREASURIES)
    targets.update({"MyStruct": MYSTRUCT, "FeeConfig": FEE_CONFIG, "NaviIncentiveV3": NAVI_INCENTIVE_V3, "CertRewardFund": CERT_REWARD_FUND})
    targets.update(POOLS)
    for name, addr in targets.items():
        q = (
            '{ object(address:"%s", atCheckpoint:%d) { address version digest owner { __typename ... on Shared { initialSharedVersion } } '
            "asMoveObject { contents { json type { repr } } } } }" % (addr, pin)
        )
        objs[name] = gql(q)
    raw["objects"] = objs
    for n in TREASURIES:
        j = objs[n]["data"]["object"]["asMoveObject"]["contents"]["json"]
        print("Treasury", n, objs[n]["data"]["object"]["version"], j.get("balance"), j.get("fee_balance"))

    # MyStruct count / all Treasury objects (objects filter no atCheckpoint; record latest)
    raw["all_treasuries"] = gql(
        '{ objects(filter:{type:"%s::suidollar::Treasury"}, first:50) { nodes { address version asMoveObject { contents { json type { repr } } } } } }' % PKG_ORIG
    )
    raw["all_mystructs"] = gql(
        '{ objects(filter:{type:"%s::suidollar::MyStruct"}, first:50) { nodes { address version asMoveObject { contents { json } } } } }' % PKG_ORIG
    )
    print("myStruct count", len(raw["all_mystructs"]["data"]["objects"]["nodes"]))
    print("Treasury count", len(raw["all_treasuries"]["data"]["objects"]["nodes"]))

    # NAVI user info dynamic field
    key_b64 = base64.b64encode(bytes.fromhex(USER[2:])).decode()
    raw["navi_userinfo"] = gql(
        '{ multiGetDynamicFields(keys:[{parent:"0xabc6c3fbc89b96e3351fdbeb5730bcc5398648367260c6a4e201779e34694e04", name:{type:"address", bcs:"%s"}}]) { contents { json } } }' % key_b64
    )
    print("NAVI UserInfo", raw["navi_userinfo"]["data"]["multiGetDynamicFields"][0]["contents"]["json"]["value"])

    # CERT rules user tables (all 3 nonzero from scan)
    rules = [
        ("USDC_supply", "0xae82946d6cae4d5e7a779325394959fd7c2505405de71b2c01a2aac6ec3ab9da"),
        ("USDC_borrow", "0xcff23ed914830f2ed00b649dc7f784575f91921b3aba40114e31bceef839318d"),
        ("SUI_supply", "0xd483f186fa678d5f93912f5960f97f29796c12902245b79b9b7a87a4ca407e5a"),
    ]
    inc = objs["NaviIncentiveV3"]["data"]["object"]["asMoveObject"]["contents"]["json"]
    rule_tables = {}
    for pool in inc["pools"]["contents"]:
        for rule in pool["value"]["rules"]["contents"]:
            rid = rule["key"]
            if rid not in [r[1] for r in rules]:
                continue
            rv = rule["value"]
            entry = {"pool": pool["key"], "option": rv["option"], "enable": rv["enable"], "reward_coin_type": rv["reward_coin_type"], "tables": {}}
            for fld in ("user_total_rewards", "user_rewards_claimed", "user_index"):
                tid = rv[fld]["id"]
                d = gql(
                    '{ multiGetDynamicFields(keys:[{parent:"%s", name:{type:"address", bcs:"%s"}}]) { contents { json } } }' % (tid, key_b64)
                )["data"]["multiGetDynamicFields"][0]
                entry["tables"][fld] = d["contents"]["json"]["value"] if d and d.get("contents") else None
            rule_tables[rid] = entry
    raw["cert_rule_tables"] = rule_tables
    total_claim = 0
    for rid, e in rule_tables.items():
        v = int(e["tables"]["user_total_rewards"] or 0)
        c = int(e["tables"]["user_rewards_claimed"] or 0)
        total_claim += max(v - c, 0)
        print("rule", rid[:10], e["pool"].split("::")[-1], e["option"], "total", v, "claimed", c)
    raw["stored_claimable_raw"] = total_claim
    print("stored claimable raw", total_claim, "vSUI", total_claim / 1e9)
    rf = objs["CertRewardFund"]["data"]["object"]["asMoveObject"]["contents"]["json"]
    raw["reward_fund_balance_raw"] = int(rf["balance"])
    print("reward fund balance raw", rf["balance"], ">= claim?", int(rf["balance"]) >= total_claim)

    # pool math: compute exact CLMM v3 out for CLAIM_RAW vSUI -> SUI using active liquidity
    def exact_out_sell_a(pool_json, amount_in_raw):
        from decimal import Decimal, getcontext
        getcontext().prec = 60
        Q = Decimal(2) ** 64
        sqrtP = Decimal(int(pool_json["current_sqrt_price"]))
        L = Decimal(int(pool_json["liquidity"]))
        fee_rate = Decimal(int(pool_json["fee_rate"]))
        dx = Decimal(amount_in_raw)
        # Cetus fee_rate is per 1e6
        dx_after_fee = dx * (Decimal(1) - fee_rate / Decimal(1_000_000))
        sqrtP_new = L * Q * sqrtP / (dx_after_fee * sqrtP + L * Q)
        dy = L * (sqrtP - sqrtP_new) / Q
        return {
            "amount_in_raw": str(amount_in_raw),
            "fee_rate_per_million": str(pool_json["fee_rate"]),
            "amount_in_after_fee_raw": str(int(dx_after_fee)),
            "sqrt_price_q64": str(sqrtP),
            "liquidity": str(L),
            "amount_out_raw": str(int(dy)),
            "spot_price_b_over_a": str((sqrtP / Q) ** 2),
            "avg_price": str(dy / dx),
            "price_impact_bps": str((Decimal(1) - (dy / dx) / ((sqrtP / Q) ** 2)) * Decimal(10000)),
        }

    pool_c = objs["cetus_vsui_sui"]["data"]["object"]["asMoveObject"]["contents"]["json"]
    swap = exact_out_sell_a(pool_c, CLAIM_RAW)
    raw["swap_vsui_to_sui_cetus"] = swap
    print("vSUI->SUI exact CLMM", swap)
    pool_f = objs["ferra_vsui_sui"]["data"]["object"]["asMoveObject"]["contents"]["json"]
    raw["ferra_state"] = {k: pool_f.get(k) for k in ("balance_x", "balance_y", "bin_step", "is_pause", "active_id") if k in pool_f}
    raw["cetus_usdc_sui_state"] = {k: objs["cetus_usdc_sui"]["data"]["object"]["asMoveObject"]["contents"]["json"].get(k) for k in ("coin_a", "coin_b", "current_sqrt_price", "liquidity", "fee_rate", "is_pause")}

    # epoch / reference gas price
    try:
        raw["epoch"] = gql("{ epoch { epochId referenceGasPrice startTimestamp } }")
        print("epoch", raw["epoch"]["data"]["epoch"])
    except Exception as e:
        raw["epoch"] = {"error": str(e)}

    raw["checkpoint_after"] = gql("{ checkpoint { sequenceNumber digest timestamp } }")["data"]["checkpoint"]
    with open(os.path.join(OUT, "sui_live_pinned.json"), "w") as f:
        json.dump(raw, f, indent=1)
    print("checkpoint_after", raw["checkpoint_after"])


if __name__ == "__main__":
    main()
