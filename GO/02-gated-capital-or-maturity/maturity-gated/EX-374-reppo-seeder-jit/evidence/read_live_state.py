#!/usr/bin/env python3
"""Read-only live state collector for EX-374 (Base) at pinned block 77089636.
Public RPC only; no keys. Saves raw eth_call/eth_getStorageAt requests/results.
"""
import json, urllib.request, time, os
from Crypto.Hash import keccak

URL = "https://base-rpc.publicnode.com"
PIN = 77089636
OUT = os.path.join(os.path.dirname(__file__), "live_state_base_77089636.json")

SM = "0x2629A8083065938B533b117704935D727270eE7A"
PM = "0x5C563f853eb4db33005A5C1aD9290e8560254A80"
VE = "0x0EFBE19Cb7B07D934D01990a8989E9CaA98b9009"
REPPO = "0xFf8104251E7761163faC3211eF5583FB3F8583d6"
EXY = "0xA35Cd1e7e0411986FDfb1E4E0f76741DaF66b075"
LBM = "0x15B15FA54b629C634958E8BD639b2fc8af654974"
RELY = "0xfc28f881426a2931ec01b7392fe7bd87de220222"
WETH = "0x4200000000000000000000000000000000000006"
USDC = "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
SLOC = 0xdf88fb1a41355f3f7351787b1f5934c1e1f75eeff562a12b95203e1d5fa4b700

def k256(b):
    h = keccak.new(digest_bits=256); h.update(b); return h.digest()
def sel(sig):
    return "0x" + k256(sig.encode())[:4].hex()
def enc_arg(a):
    if isinstance(a, str) and a.startswith("0x") and len(a) == 42:
        return "0" * 24 + a[2:].lower()
    return int(a).to_bytes(32, "big").hex()
def calldata(sig, args=()):
    return sel(sig) + "".join(enc_arg(a) for a in args)
def map_slot_i(key, slot):
    return int.from_bytes(k256(int(key).to_bytes(32, "big") + int(slot).to_bytes(32, "big")), "big")

def rpc_batch(calls, chunk=80):
    out = []
    for i in range(0, len(calls), chunk):
        body = calls[i:i+chunk]
        for att in range(6):
            try:
                req = urllib.request.Request(URL, data=json.dumps(body).encode(),
                      headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(req, timeout=90) as r:
                    res = json.loads(r.read())
                if len(res) != len(body):
                    raise Exception("batch length mismatch")
                out += res
                break
            except Exception as e:
                if att == 5:
                    raise
                time.sleep(1.2 * (att + 1))
        time.sleep(0.05)
    return out

def main():
    raw = []
    def add_eth(method, params, label):
        raw.append({"label": label, "method": method, "params": params})

    add_eth("eth_chainId", [], "chainId")
    add_eth("eth_getBlockByNumber", [hex(PIN), False], "block")
    for name, a in [("SM", SM), ("SM_impl", "0xeAd1A577B02829b7F634aD7eE30Fbbc2CDF7e478"),
                    ("PM", PM), ("PM_impl", "0x474d4f03dac62C9444610ba0a2325bFb4cA57D9A"),
                    ("VE", VE), ("VE_impl", "0x0Ace0E652aDD81C8907E4AE8Fd07aDbDec1bF988"),
                    ("REPPO", REPPO), ("REPPO_impl", "0x7BaB5D2e3EbdE7293888B3f4c022aAAAD88Ae2db")]:
        add_eth("eth_getCode", [a, hex(PIN)], "code:" + name)

    def add_call(label, to, sig, args=()):
        add_eth("eth_call", [{"to": to, "data": calldata(sig, args)}, hex(PIN)], label)
    add_call("VE.currentEpoch", VE, "currentEpoch()")
    add_call("VE.epochLength", VE, "epochLength()")
    add_call("VE.epochEnd(201)", VE, "epochEnd(uint256)", [201])
    add_call("VE.epochEnd(202)", VE, "epochEnd(uint256)", [202])
    add_call("SM.owner", SM, "owner()")
    add_call("SM.getTaxRate", SM, "getTaxRate()")

    valid_subnets = list(range(1, 81))
    for sid in valid_subnets:
        add_call(f"SM.validSubnet({sid})", SM, "validSubnet(uint256)", [sid])

    # State reads for the 14 valid subnets (validated from previous read; script rechecks valid below)
    known_valid = [1, 5, 7, 10, 13, 17, 18, 21, 22, 23, 24, 25, 27, 28]
    for sid in known_valid:
        add_call(f"SM.getSeedingEnabled({sid})", SM, "getSeedingEnabled(uint256)", [sid])
        add_call(f"SM.getSeederFeeShare({sid})", SM, "getSeederFeeShare(uint256)", [sid])
        add_call(f"SM.getPodOwnerEmissionSharePercentage({sid})", SM, "getPodOwnerEmissionSharePercentage(uint256)", [sid])
        add_call(f"SM.getSubnetPrimaryToken({sid})", SM, "getSubnetPrimaryToken(uint256)", [sid])
        add_call(f"SM.getReppoEmissionsPerEpoch({sid})", SM, "getReppoEmissionsPerEpoch(uint256)", [sid])
        add_call(f"SM.getPrimaryTokenEmissionsPerEpoch({sid})", SM, "getPrimaryTokenEmissionsPerEpoch(uint256)", [sid])
        add_call(f"SM.subnetOwner({sid})", SM, "subnetOwner(uint256)", [sid])
        add_call(f"PM.getTotalSubnetExternalREPPOContributions(201,{sid})", PM, "getTotalSubnetExternalREPPOContributions(uint256,uint256)", [201, sid])
        add_call(f"PM.getSubnetReppoSeedings({sid})", PM, "getSubnetReppoSeedings(uint256)", [sid])
        add_call(f"PM.getSubnetPrimaryTokenSeedings({sid})", PM, "getSubnetPrimaryTokenSeedings(uint256)", [sid])
        eb = map_slot_i(sid, SLOC + 8)
        epb = map_slot_i(201, eb)
        slot0 = "0x" + epb.to_bytes(32, "big").hex()
        slot1 = "0x" + (epb + 1).to_bytes(32, "big").hex()
        add_eth("eth_getStorageAt", [SM, slot0, hex(PIN)], f"storage:earnings[{sid}][201].reppo")
        add_eth("eth_getStorageAt", [SM, slot1, hex(PIN)], f"storage:earnings[{sid}][201].primary")

    for name, tok in [("REPPO", REPPO), ("EXY", EXY), ("LBM", LBM), ("RELY", RELY), ("USDC", USDC), ("WETH", WETH)]:
        for holder_name, holder in [("SM", SM), ("PM", PM), ("VE", VE)]:
            if name in ("REPPO", "USDC", "WETH") or holder_name == "SM":
                add_call(f"{name}.balanceOf({holder_name})", tok, "balanceOf(address)", [holder])
        add_call(f"{name}.symbol", tok, "symbol()")
        add_call(f"{name}.decimals", tok, "decimals()")
        add_call(f"{name}.totalSupply", tok, "totalSupply()")

    # Liquid exit venues / pools
    pools = {
        "REPPO_USDC_V3": "0xdf7470b0Fc66F216aD687416958C115e72AaD1fb",
        "REPPO_WETH_V3": "0x2EF682177554f616fAE331796EBBFBf835E9Ed3b",
        "EXY_WETH_AERO": "0xd5310f07c773e6cfb6a332dc126f983e65cd5bcd",
        "LBM_USDC_V2": "0x674814cfc81f9415859e814c7cf103c8b897cacb",
    }
    for pn, p in pools.items():
        for sig in ["token0()", "token1()", "fee()", "liquidity()", "slot0()"]:
            if pn == "EXY_WETH_AERO" and sig in ("fee()", "liquidity()", "slot0()"):
                continue
            if pn == "LBM_USDC_V2" and sig in ("fee()", "liquidity()", "slot0()"):
                continue
            add_call(f"{pn}.{sig}", p, sig)
        if pn == "EXY_WETH_AERO":
            add_call(f"{pn}.getReserves", p, "getReserves()")
        if pn == "LBM_USDC_V2":
            add_call(f"{pn}.getReserves", p, "getReserves()")
        for tok, nm in [(REPPO, "REPPO"), (USDC, "USDC"), (WETH, "WETH"), (EXY, "EXY"), (LBM, "LBM")]:
            add_call(f"{pn}.balanceOf({nm})", tok, "balanceOf(address)", [p])

    # Flashloan lender probes
    AAVE = "0xA238Dd80C259a72e81d7e4664a9801593F98d1c5"
    BAL = "0xBA12222222228d8Ba445958a75a0704d566BF2C8"
    MORPHO = "0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb"
    for name, a in [("AAVE_V3_POOL", AAVE), ("BALANCER_V2_VAULT", BAL), ("MORPHO_BLUE", MORPHO)]:
        add_eth("eth_getCode", [a, hex(PIN)], "code:" + name)
        add_call(f"{name}.REPPO_balance", REPPO, "balanceOf(address)", [a])
    add_call("AAVE.getReserveTokensAddresses(REPPO)", AAVE, "getReserveTokensAddresses(address)", [REPPO])
    add_call("BALANCER.getPoolTokens_dummy", BAL, "getAuthorizer()")

    # Gas / L1 fee oracle
    GPO = "0x420000000000000000000000000000000000000F"
    add_eth("eth_gasPrice", [], "gasPrice")
    for sig in ["l1BaseFee()", "blobBaseFee()", "baseFeeScalar()", "blobBaseFeeScalar()"]:
        add_call("GPO." + sig, GPO, sig)
    # getL1Fee(bytes) proper ABI encoding for 200 nonzero bytes
    from eth_abi import encode as abi_encode
    data = sel("getL1Fee(bytes)") + abi_encode(["bytes"], [b"\x01" * 200]).hex()
    add_eth("eth_call", [{"to": GPO, "data": data}, hex(PIN)], "GPO.getL1Fee(200bytes)")

    # execute in batches preserving ids
    calls = []
    for i, item in enumerate(raw):
        calls.append({"jsonrpc": "2.0", "id": i + 1, "method": item["method"], "params": item["params"]})
    responses = rpc_batch(calls)
    by_id = {r["id"]: r for r in responses}
    out = {"pinned_block": PIN, "rpc": "base publicnode (no key)", "reads": []}
    for i, item in enumerate(raw):
        r = by_id.get(i + 1, {})
        out["reads"].append({"label": item["label"], "method": item["method"], "params": item["params"],
                             "result": r.get("result"), "error": r.get("error")})
    with open(OUT, "w") as f:
        json.dump(out, f, indent=1)
    print("wrote", OUT, "reads", len(out["reads"]))

if __name__ == "__main__":
    main()
