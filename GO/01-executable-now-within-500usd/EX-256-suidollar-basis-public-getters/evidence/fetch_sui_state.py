#!/usr/bin/env python3
"""Fresh read-only Sui mainnet verification for EX-256 (SuiDollar Basis).

No transactions, no signing, no keys. Queries public Sui GraphQL and writes raw JSON.
"""
import base64
import json
import os
import urllib.request

OUT = os.path.dirname(os.path.abspath(__file__))
GQL = "https://graphql.mainnet.sui.io/graphql"
PKG_ORIG = "0xe8087c2b86351ce15e8d72e83a39c5772c0b1d054015ae9671305e686cef5034"
PKG_V2 = "0x13f41b997e6da86c71a4d68f489b017a3148e7b87124d7ac745108e7162d7efb"
TREASURIES = {
    "USDC": "0x2bacbc6b3f00c2c2193a11b35fefdb6fa05257233b4d81be4f7930a5eaca5281",
    "SUI": "0x6ca3fa8900aa1e0fcb4c4150fdbbdf39167c5d0df7d8c8315fe15b68308c1d2e",
    "wUSDC": "0x67c4e948e28f5e93768a7ec97ae6429ae93d8ed60770963885223db2e1c2aa6b",
    "WETH": "0xe34f0361ddd3a29fc41a9c6436cd5f696e314d2fe3a38671e1182b202298aba4",
}
MYSTRUCT = "0x34817dc91fa3a32500a4e461fb71f5b6c095417cba3d19ec00de0cf79e14eee2"
FEE_CONFIG = "0xaa29fad064e1964f78d3529704a04f1c76a003c11bfe297aa43f3efa86fa5e44"
NAVI_STORAGE = "0xbb4e2f4b6205c2e2a2db47aeb4f830796ec7c005f88537ee775986639bc442fe"
NAVI_INCENTIVE_V3 = "0x62982dad27fb10bb314b3384d5de8d2ac2d72ab2dbeae5d801dbdb9efa816c80"
CERT_REWARD_FUND = "0x7093cf7549d5e5b35bfde2177223d1050f71655c7f676a5e610ee70eb4d93b5c"
CERT_TYPE = "0x549e8b69270defbfafd4f94e17ec44cdbdd99820b33bda2278dea3b9a32d3f55::cert::CERT"
USER = "0x70b4dc08a774a57f7b3f67a66f05fdd6720519e1086f9a846f274a74ff5a28f6"
EXPLOIT_TX = "5qQ4ZMVxicvxbwVtVmSugLF2k1urYtqxtMwwMfVWHNY4"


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
        raw = r.read().decode()
    out = json.loads(raw)
    if out.get("errors"):
        raise RuntimeError(out["errors"])
    return out


def main():
    raw = {}
    cp_before = gql("{ checkpoint { sequenceNumber digest timestamp } }")
    raw["checkpoint_before"] = cp_before
    cp = cp_before["data"]["checkpoint"]

    pkg_v2 = gql(
        """{ package(address:"%s") { address version modules { nodes { name
        functions { nodes { name visibility } } } } } }""" % PKG_V2
    )
    raw["package_v2"] = pkg_v2
    funcs = {}
    for m in pkg_v2["data"]["package"]["modules"]["nodes"]:
        funcs[m["name"]] = {f["name"]: f["visibility"] for f in m["functions"]["nodes"]}
    raw["package_v2_functions"] = funcs

    pkg_orig = gql(
        """{ package(address:"%s") { address version modules { nodes { name
        functions { nodes { name visibility } } } } } }""" % PKG_ORIG
    )
    raw["package_orig"] = pkg_orig

    # object contents for all four treasuries + MyStruct + FeeConfig
    objs = {}
    for name, addr in list(TREASURIES.items()) + [("MyStruct", MYSTRUCT), ("FeeConfig", FEE_CONFIG), ("NaviIncentiveV3", NAVI_INCENTIVE_V3), ("CertRewardFund", CERT_REWARD_FUND)]:
        q = """{ object(address:"%s") { address version digest asMoveObject { contents { json type { repr } } } } }""" % addr
        objs[name] = gql(q)
    raw["objects"] = objs

    # all Treasury objects of the original package type (may include new types)
    tr = gql(
        """{ objects(filter:{type:"%s::suidollar::Treasury"}, first:50) { nodes {
        address version asMoveObject { contents { json type { repr } } } } } }""" % PKG_ORIG
    )
    raw["all_treasuries"] = tr

    # NAVI storage dynamic field: UserInfo for account address
    key_b64 = base64.b64encode(bytes.fromhex(USER[2:])).decode()
    # find parent from known storage? Reproduce dossier query.
    for parent in [
        "0xabc6c3fbc89b96e3351fdbeb5730bcc5398648367260c6a4e201779e34694e04",
        NAVI_STORAGE,
    ]:
        q = """{ multiGetDynamicFields(keys:[{parent:"%s", name:{type:"address", bcs:"%s"}}]) { contents { json } } }""" % (parent, key_b64)
        raw["navi_userinfo_" + parent] = gql(q)

    # NAVI incentive pools/rules, user total rewards and claimed for CERT rules
    inc = objs["NaviIncentiveV3"]["data"]["object"]["asMoveObject"]["contents"]["json"]
    rules = []
    for pool in inc["pools"]["contents"]:
        if not (pool["key"].endswith("usdc::USDC") or pool["key"].endswith("sui::SUI")):
            continue
        for rule in pool["value"]["rules"]["contents"]:
            rv = rule["value"]
            if not rv["reward_coin_type"].endswith("::cert::CERT"):
                continue
            entry = {
                "pool_key": pool["key"],
                "rule_id": rule["key"],
                "asset": rv.get("asset"),
                "option": rv["option"],
                "enable": rv["enable"],
                "reward_coin_type": rv["reward_coin_type"],
                "rate": rv.get("rate"),
                "last_update_at": rv.get("last_update_at"),
                "tables": {},
            }
            for fld in ("user_total_rewards", "user_rewards_claimed", "user_index"):
                tid = rv[fld]["id"]
                q = """{ multiGetDynamicFields(keys:[{parent:"%s", name:{type:"address", bcs:"%s"}}]) { contents { json } } }""" % (tid, key_b64)
                res = gql(q)
                entry["tables"][fld] = {
                    "table_id": tid,
                    "raw": res,
                    "value": (res["data"]["multiGetDynamicFields"][0] or {}).get("contents", {}).get("json", {}).get("value")
                    if res["data"]["multiGetDynamicFields"][0] and res["data"]["multiGetDynamicFields"][0].get("contents")
                    else None,
                }
            rules.append(entry)
    raw["cert_rules"] = rules

    # CERT coin metadata + supply
    raw["cert_metadata"] = gql(
        """{ coinMetadata(coinType:"%s") { decimals name symbol description iconUrl supply } }""" % CERT_TYPE
    )

    # recent transactions touching the SureDollar package or NAVI claim? search transaction blocks maybe not.
    # Exploit tx (verify historical)
    raw["exploit_tx"] = gql(
        """{ transaction(digest:"%s") { digest effects { timestamp status events { nodes { contents { type { repr } json } } } } } }""" % EXPLOIT_TX
    )

    cp_after = gql("{ checkpoint { sequenceNumber digest timestamp } }")
    raw["checkpoint_after"] = cp_after
    raw["pin_used"] = cp
    with open(os.path.join(OUT, "sui_state_raw.json"), "w") as f:
        json.dump(raw, f, indent=1)

    # compact summary
    fns = funcs.get("suidollar", {})
    print("checkpoint_before", cp)
    print("checkpoint_after", cp_after["data"]["checkpoint"])
    print("v2 package version", pkg_v2["data"]["package"]["version"])
    print("public getters", {k: fns.get(k) for k in ("get_balance", "get_fee_balance", "get_account_cap")})
    print("claimable funcs", {k: v for k, v in fns.items() if "claim" in k.lower() or "withdraw" in k.lower() or "deposit" in k.lower()})
    for name, addr in TREASURIES.items():
        j = objs[name]["data"]["object"]["asMoveObject"]["contents"]["json"]
        print("Treasury", name, objs[name]["data"]["object"]["version"], j.get("balance"), j.get("fee_balance"))
    print("MyStruct", objs["MyStruct"]["data"]["object"]["asMoveObject"]["contents"]["json"])
    print("FeeConfig", objs["FeeConfig"]["data"]["object"]["asMoveObject"]["contents"]["json"])
    total = 0
    for r in rules:
        tr_v = r["tables"]["user_total_rewards"]["value"]
        cl_v = r["tables"]["user_rewards_claimed"]["value"]
        print("rule", r["rule_id"], "option", r["option"], "enable", r["enable"], r["pool_key"].split("::")[-1], "total", tr_v, "claimed", cl_v)
        if tr_v:
            total += int(tr_v)
    print("claimable raw", total, "vSUI", total / 1e9)
    rf = objs["CertRewardFund"]["data"]["object"]["asMoveObject"]["contents"]["json"]
    print("RewardFund balance", rf["balance"], rf["coin_type"])
    print("CERT metadata", raw["cert_metadata"]["data"]["coinMetadata"])


if __name__ == "__main__":
    main()
