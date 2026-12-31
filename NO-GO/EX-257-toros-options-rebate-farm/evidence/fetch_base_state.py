#!/usr/bin/env python3
"""Fresh read-only Base mainnet verification for EX-257 (Toros Options).

Uses public RPC (https://base-rpc.publicnode.com). Pins one exact block and records raw
JSON-RPC responses. No transactions, no signing, no keys.
"""
import json
import os
import time
import urllib.request

OUT = os.path.dirname(os.path.abspath(__file__))
RPC = "https://base-rpc.publicnode.com"

ADDR = {
    "MarketProxy": "0xcC3f04C5AF8dFa03a829C5648d05AC3713A7c9b8",
    "MarketImpl": "0x54B0a55748F06ED102830290a812f22b6bb7aF2c",
    "AdminMod": "0x9ad033773c9293BfD546026481676bD419eBD676",
    "ViewMod": "0xB3B207fCcE9306AF5bE57bFD9c21765fDe656F1b",
    "OpenIncentive": "0x4cF72acaAfA954DCAB42d3d71FA1E5184CB1dc3F",
    "OracleProxy": "0x8fFa842026874259b47603fcB2394Dccb530A25C",
    "OracleImpl": "0x2da64844Cf8920a5D9338308dCA7a5ED91149201",
    "Guard": "0xB95fCF41704B53a56870428461473Dc1073e58b4",
    "ChamberFactory": "0x49Afe3abCf66CF09Fab86cb1139D8811C8afe56F",
    "ChamberImpl": "0x7256070A6340E0A8D8a2B4Ec3969bb4C5977EC3c",
    "OwnerSafe": "0x4A83129Ce9C8865EF3f91Fc87130dA25b64F9100",
    "DustProxy": "0x2d69EF8E5162a1F2eBb5B446D5f5c7574fb021c9",
    "USDC": "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913",
    "OptionTokenMaster": "0x8062a43e11EF26848eC041d86DcA7013802C1a7d",
    "AssetHandler": "0x559082da2Be5b23bF4339Fd610Cd4404Fe5f8013",
    "OPTION_ASSET": "0x4BB4C3CDc7562f08e9910A0C7D8bB7e108861eB4",
}
SUB_ID_TEST = 39614082287924319838578023168
SUB_ID_DOSSIER = 39614082287924319838578023180
# known spot/mark for instrument key computed on-chain


def rpc(method, params):
    req = urllib.request.Request(
        RPC,
        data=json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        out = json.loads(r.read().decode())
    if "error" in out:
        return {"error": out["error"]}
    return out["result"]


def enc_call(sig, argtypes=None, args=None, rettype=None):
    """Use eth_abi to encode calldata and decode return."""
    from eth_utils import keccak
    from eth_abi import encode, decode
    selector = keccak(text=sig)[:4].hex()
    data = "0x" + selector
    if argtypes:
        data += encode(argtypes, args).hex()
    return data


def decode_ret(sig, argtypes, args, rettype, raw):
    from eth_abi import decode
    from eth_utils import keccak
    if raw.startswith("0x"):
        raw = raw[2:]
    try:
        vals = decode([rettype], bytes.fromhex(raw))
        return vals[0]
    except Exception as e:
        return {"decode_error": str(e), "raw": "0x" + raw}


def main():
    raw = {}
    blk = os.environ.get("PIN_BLOCK")
    if blk and not blk.startswith("0x"):
        blk = hex(int(blk))
    if not blk:
        blk = rpc("eth_blockNumber", [])
    if isinstance(blk, int): blk = hex(blk)
    block = rpc("eth_getBlockByNumber", [blk, False])
    pin = int(blk, 16) if isinstance(blk, str) else int(blk, 16)
    raw["pin"] = {"block_hex": blk, "block_number": pin, "header": block}
    print("pin block", pin, "ts", int(block["timestamp"], 16), "hash", block["hash"])

    def call(name, to, sig, argtypes=None, args=None, rettype="uint256"):
        data = enc_call(sig, argtypes, args)
        res = rpc("eth_call", [{"to": to, "data": data}, blk])
        if isinstance(res, dict) and "error" in res:
            out = {"call": sig, "to": to, "raw_response": res}
        else:
            out = {"call": sig, "to": to, "data": data, "raw_result": res}
            out["decoded"] = decode_ret(sig, argtypes, args, rettype, res)
        raw[name] = out
        return out

    INC = ADDR["OpenIncentive"]
    MKT = ADDR["MarketProxy"]
    ROUTES = [
        ("incentive.usdc", INC, "usdc()", None, None, "address"),
        ("incentive.market", INC, "market()", None, None, "address"),
        ("incentive.setup", INC, "setup()", None, None, "address"),
        ("incentive.vaultFactory", INC, "vaultFactory()", None, None, "address"),
        ("incentive.vaultBps", INC, "vaultBps()", None, None, "uint256"),
        ("incentive.dailyCap6", INC, "dailyCap6()", None, None, "uint256"),
        ("incentive.keeper", INC, "keeper()", None, None, "address"),
        ("incentive.currentDay", INC, "currentDay()", None, None, "uint64"),
        ("incentive.spentToday6", INC, "spentToday6()", None, None, "uint192"),
        ("incentive.MAX_BPS", INC, "MAX_BPS()", None, None, "uint256"),
        ("incentive.bpsOf.MarketProxy", INC, "bpsOf(address)", ["address"], [MKT], "uint256"),
        ("incentive.bpsOf.ChamberFactory", INC, "bpsOf(address)", ["address"], [ADDR["ChamberFactory"]], "uint256"),
        ("market.owner", MKT, "owner()", None, None, "address"),
        ("market.openIncentive", MKT, "openIncentive()", None, None, "address"),
        ("market.availableBuffer", MKT, "availableBuffer()", None, None, "uint256"),
        ("market.totalEscrowed", MKT, "totalEscrowed()", None, None, "uint256"),
        ("usdc.balance.OpenIncentive", ADDR["USDC"], "balanceOf(address)", ["address"], [INC], "uint256"),
        ("usdc.balance.MarketProxy", ADDR["USDC"], "balanceOf(address)", ["address"], [MKT], "uint256"),
        ("usdc.balance.OwnerSafe", ADDR["USDC"], "balanceOf(address)", ["address"], [ADDR["OwnerSafe"]], "uint256"),
        ("usdc.balance.DustProxy", ADDR["USDC"], "balanceOf(address)", ["address"], [ADDR["DustProxy"]], "uint256"),
        ("usdc.balance.ChamberFactory", ADDR["USDC"], "balanceOf(address)", ["address"], [ADDR["ChamberFactory"]], "uint256"),
        ("factory.isPaused", ADDR["ChamberFactory"], "isPaused()", None, None, "bool"),
        ("factory.getExitCooldown", ADDR["ChamberFactory"], "getExitCooldown()", None, None, "uint256"),
        ("factory.owner", ADDR["ChamberFactory"], "owner()", None, None, "address"),
        ("safe.threshold", ADDR["OwnerSafe"], "getThreshold()", None, None, "uint256"),
        ("safe.nonce", ADDR["OwnerSafe"], "nonce()", None, None, "uint256"),
        ("assetHandler.assetMaxPriceAge", ADDR["AssetHandler"], "assetMaxPriceAge(address)", ["address"], [MKT], "uint256"),
    ]
    for name, to, sig, at, av, rt in ROUTES:
        o = call(name, to, sig, at, av, rt)
        print(name, o.get("decoded", o.get("raw_response")))

    # Safe owners
    data = enc_call("getOwners()")
    res = rpc("eth_call", [{"to": ADDR["OwnerSafe"], "data": data}, blk])
    raw["safe.owners"] = {"call": "getOwners()", "raw_result": res}
    try:
        from eth_abi import decode
        owners = decode(["address[]"], bytes.fromhex(res[2:]))[0]
        raw["safe.owners"]["decoded"] = owners
        print("safe.owners", owners)
    except Exception as e:
        print("owners decode err", e)

    # marketConfig() dynamic struct: fetch ABI from /tmp if present
    if os.path.exists("/tmp/MarketImpl_source.json"):
        d = json.load(open("/tmp/MarketImpl_source.json"))
        abi = json.loads(d["ABI"])
        for item in abi:
            if item.get("type") == "function" and item.get("name") in ("marketConfig", "instruments", "instrumentKey", "bsBand", "owner", "openIncentive"):
                print("ABI", item["name"], item.get("inputs"), item.get("outputs"))

    # instrument key & oracle mark for the two subIds
    # instrumentKey((address,uint96)) selector
    for label, sub in (("test", SUB_ID_TEST), ("dossier", SUB_ID_DOSSIER)):
        # tuple encoded as (address,uint96)
        from eth_abi import encode, decode
        from eth_utils import keccak
        key_sig = "instrumentKey((address,uint96))"
        sel = keccak(text=key_sig)[:4].hex()
        arg = encode(["address", "uint96"], [ADDR["OPTION_ASSET"], sub]).hex()
        res = rpc("eth_call", [{"to": MKT, "data": "0x" + sel + arg}, blk])
        raw[f"instrumentKey.{label}"] = {"raw_result": res, "sub_id": str(sub)}
        print("instrumentKey", label, res)
        if isinstance(res, str) and len(res) == 66:
            key = res
            # instruments(bytes32) -> (bool allowed,bool isCall,uint64 expiry,uint128 strike, ...)
            # discover output via raw call + ABI decode; use simple static decode attempt
            # Use ABI from MarketImpl if available
            # oracle hasPrice(bytes32), getUpdatedAt(bytes32)
            for fname, ret in (("hasPrice(bytes32)", "bool"), ("getUpdatedAt(bytes32)", "uint256")):
                s2 = keccak(text=fname)[:4].hex()
                a2 = encode(["bytes32"], [bytes.fromhex(key[2:])]).hex()
                rr = rpc("eth_call", [{"to": ADDR["OracleProxy"], "data": "0x" + s2 + a2}, blk])
                dec = None
                if isinstance(rr, str):
                    try:
                        dec = decode([ret], bytes.fromhex(rr[2:]))[0]
                    except Exception:
                        dec = None
                raw[f"oracle.{fname.split('(')[0]}.{label}"] = {"raw_result": rr, "decoded": dec, "key": key}
                print("oracle", fname, label, dec)

    # instruments(bytes32), bsBand(tuple), marketConfig(), executor
    from eth_abi import encode, decode
    from eth_utils import keccak
    if os.path.exists("/tmp/MarketImpl_source.json"):
        abi = json.loads(json.load(open("/tmp/MarketImpl_source.json"))["ABI"])
        fns = {i["name"]: i for i in abi if i.get("type") == "function"}
        # View module ABI for view functions
        if os.path.exists("/tmp/ViewMod_source.json"):
            abi2 = json.loads(json.load(open("/tmp/ViewMod_source.json"))["ABI"])
            for i in abi2:
                if i.get("type") == "function":
                    fns[i["name"]] = i
        for fn in ("marketConfig", "executor", "instruments", "bsBand"):
            if fn in fns:
                item = fns[fn]
                print("ABI-FOUND", fn, len(item.get("outputs", [])))
        # marketConfig
        item = fns["marketConfig"]
        sel = keccak(text="marketConfig()")[:4].hex()
        rr = rpc("eth_call", [{"to": MKT, "data": "0x" + sel}, blk])
        raw["marketConfig"] = {"raw_result": rr}
        try:
            types = []
            for comp in item["outputs"][0]["components"]:
                types.append(comp["type"])
            vals = decode(["(" + ",".join(types) + ")"], bytes.fromhex(rr[2:]))[0]
            cfg = {comp["name"]: vals[i] for i, comp in enumerate(item["outputs"][0]["components"])}
            raw["marketConfig"]["decoded"] = cfg
            print("marketConfig", json.dumps(cfg, default=str))
        except Exception as e:
            print("marketConfig decode err", e)
        # executor
        sel = keccak(text="executor()")[:4].hex()
        rr = rpc("eth_call", [{"to": MKT, "data": "0x" + sel}, blk])
        raw["market.executor"] = {"raw_result": rr}
        try:
            ex = decode(["address"], bytes.fromhex(rr[2:]))[0]
            raw["market.executor"]["decoded"] = ex
            print("executor", ex)
        except Exception as e:
            print("exec err", e)
        # instruments and bsBand for both sub ids using computed keys
        for label, sub in (("test", SUB_ID_TEST), ("dossier", SUB_ID_DOSSIER)):
            keyres = raw[f"instrumentKey.{label}"]["raw_result"]
            if isinstance(keyres, str) and len(keyres) == 66:
                kb = bytes.fromhex(keyres[2:])
                sel = keccak(text="instruments(bytes32)")[:4].hex()
                rr = rpc("eth_call", [{"to": MKT, "data": "0x" + sel + encode(["bytes32"], [kb]).hex()}, blk])
                raw[f"instruments.{label}"] = {"raw_result": rr}
                try:
                    out = decode(["bool", "bool", "uint64", "uint128"], bytes.fromhex(rr[2:]))
                    raw[f"instruments.{label}"]["decoded"] = {"allowed": out[0], "isCall": out[1], "expiry": out[2], "strike": out[3]}
                    print("instruments", label, raw[f"instruments.{label}"]["decoded"])
                except Exception as e:
                    print("instruments decode err", label, e)
                # bsBand((address,uint96))
                sel = keccak(text="bsBand((address,uint96))")[:4].hex()
                arg = encode(["address", "uint96"], [ADDR["OPTION_ASSET"], sub]).hex()
                rr = rpc("eth_call", [{"to": MKT, "data": "0x" + sel + arg}, blk])
                raw[f"bsBand.{label}"] = {"raw_result": rr}
                try:
                    out = decode(["uint256", "uint256"], bytes.fromhex(rr[2:]))
                    raw[f"bsBand.{label}"]["decoded"] = {"lo": out[0], "hi": out[1]}
                    print("bsBand", label, out[0], out[1])
                except Exception as e:
                    print("bsBand decode err", label, e)

    # code hashes at pin
    code = {}
    for name, addr in ADDR.items():
        c = rpc("eth_getCode", [addr, blk])
        if isinstance(c, str):
            import hashlib
            b = bytes.fromhex(c[2:])
            code[name] = {"len": len(b), "sha256": hashlib.sha256(b).hexdigest(), "code": c if len(b) < 5000 else c[:80] + "...truncated"}
        else:
            code[name] = c
    raw["code"] = code
    for k in ("OpenIncentive", "MarketProxy", "MarketImpl", "ChamberFactory", "USDC"):
        print("code", k, code[k]["len"], code[k].get("sha256"))

    with open(os.path.join(OUT, "base_state_raw.json"), "w") as f:
        json.dump(raw, f, indent=1)


if __name__ == "__main__":
    main()
