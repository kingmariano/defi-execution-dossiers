#!/usr/bin/env python3
"""Read-only live-state collector for EX-417 (World Mobile Token, Base).
Saves raw JSON-RPC responses and external API snapshots to the evidence folder.
Usage: BASE_RPC=<base rpc> python3 collect_live_state.py
No transaction is signed or broadcast."""
import json, os, subprocess, urllib.request, sys
from Crypto.Hash import keccak

RPC = os.environ.get("BASE_RPC", "https://base-rpc.publicnode.com")
OUT = os.path.dirname(os.path.abspath(__file__))

TESTNET = "0x82cD8918aeB4FbCF859A0aBF18D9384DD3EFF429"
WMTX = "0x3e31966d4f81C72D2a55310A6365A56A4393E98D"
AERO = "0x1DDa8b6469df243971381f1f3F4137814ca68722"
HYDREX = "0x18c772b1e324256d4eAe3D444AeD7E856a6D86e2"
ATTACKER = "0x000000000000000000000000000000000000dEaD"

def rpc(method, params):
    body = json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode()
    req = urllib.request.Request(RPC, data=body, headers={"Content-Type":"application/json","User-Agent":"Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read())

def rpc_raw(method, params):
    r = rpc(method, params)
    if "error" in r and r["error"]:
        raise RuntimeError(f"{method} {params}: {r['error']}")
    return r["result"]

def calldata(sig, args=()):
    return subprocess.check_output(["cast","calldata",sig,*[str(a).lower() if isinstance(a,bool) else str(a) for a in args]], text=True).strip()

def call(to, sig, args=(), block="latest"):
    data = calldata(sig, args)
    raw = rpc_raw("eth_call", [{"to": to, "data": data}, block])
    return raw, data

def keccak_hex(hexstr):
    h = keccak.new(digest_bits=256); h.update(bytes.fromhex(hexstr[2:])); return "0x"+h.hexdigest()

def dec_uint(h):
    return int(h,16) if h and h != "0x" else None
def dec_addr(h):
    return "0x"+h[-40:] if h and h != "0x" else None
def dec_bool(h):
    return bool(int(h,16)) if h and h != "0x" else None
def dec_bytes32(h):
    return "0x"+h[2:] if h and h != "0x" else None
def dec_string(h):
    b = bytes.fromhex(h[2:])
    if len(b) < 64: return ""
    off = int.from_bytes(b[:32],"big")
    ln = int.from_bytes(b[off:off+32],"big")
    return b[off+32:off+32+ln].decode("utf-8","replace")

def fetch_json(url, outname):
    req = urllib.request.Request(url, headers={"User-Agent":"Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        data = json.loads(r.read())
    with open(os.path.join(OUT, outname), "w") as f:
        json.dump(data, f, indent=1)
    return data

def main():
    chain_id = int(rpc_raw("eth_chainId", []), 16)
    latest = int(rpc_raw("eth_blockNumber", []), 16)
    pin = int(os.environ.get("PINNED_BLOCK", str(latest)))
    pin_hex = hex(pin)
    header = rpc_raw("eth_getBlockByNumber", [pin_hex, False])
    gas_price = rpc_raw("eth_gasPrice", [])
    priority = rpc_raw("eth_maxPriorityFeePerGas", [])

    calls = {}
    def add(name, to, sig, args=(), kind="uint"):
        raw, data = call(to, sig, args, pin_hex)
        val = raw
        if kind == "uint": val = dec_uint(raw)
        elif kind == "address": val = dec_addr(raw)
        elif kind == "bool": val = dec_bool(raw)
        elif kind == "string": val = dec_string(raw)
        elif kind == "uints":
            b = bytes.fromhex(raw[2:])
            val = [int.from_bytes(b[i:i+32],"big") for i in range(0,len(b),32)]
        elif kind == "raw":
            val = raw
        calls[name] = {"to":to,"sig":sig,"args":list(args),"data":data,"raw_result":raw,"decoded":val}
        return val

    # code
    tcode = rpc_raw("eth_getCode", [TESTNET, pin_hex])
    wcode = rpc_raw("eth_getCode", [WMTX, pin_hex])
    acode = rpc_raw("eth_getCode", [AERO, pin_hex])
    code = {
        "testnet": {"address":TESTNET,"bytes":(len(tcode)-2)//2,"codehash":keccak_hex(tcode),"runtime_code":tcode},
        "wmtx": {"address":WMTX,"bytes":(len(wcode)-2)//2,"codehash":keccak_hex(wcode)},
        "aerodrome_pool": {"address":AERO,"bytes":(len(acode)-2)//2,"codehash":keccak_hex(acode)},
    }
    with open(os.path.join(OUT,"testnet_runtime_code.hex"),"w") as f: f.write(tcode+"\n")

    add("testnet.owner", TESTNET, "owner()", (), "address")
    add("testnet.paused", TESTNET, "paused()", (), "bool")
    add("testnet.totalStake", TESTNET, "totalStake()", (), "uint")
    add("testnet.getCurrentTimePublic", TESTNET, "getCurrentTimePublic()", (), "uint")
    add("testnet.stakingDeadline", TESTNET, "stakingDeadline()", (), "uint")
    add("testnet.stakes.attacker", TESTNET, "stakes(address)", (ATTACKER,), "uints")
    add("testnet.calculateReward.attacker", TESTNET, "calculateReward(address)", (ATTACKER,), "uint")
    add("testnet.REWARD_RATE", TESTNET, "REWARD_RATE()", (), "uint")
    add("testnet.PRECISION", TESTNET, "PRECISION()", (), "uint")
    add("testnet.SECONDS_IN_MONTH", TESTNET, "SECONDS_IN_MONTH()", (), "uint")
    add("wmtx.name", WMTX, "name()", (), "string")
    add("wmtx.symbol", WMTX, "symbol()", (), "string")
    add("wmtx.decimals", WMTX, "decimals()", (), "uint")
    add("wmtx.totalSupply", WMTX, "totalSupply()", (), "uint")
    add("wmtx.balanceOf.testnet", WMTX, "balanceOf(address)", (TESTNET,), "uint")
    add("wmtx.balanceOf.attacker", WMTX, "balanceOf(address)", (ATTACKER,), "uint")
    add("wmtx.balanceOf.aerodrome", WMTX, "balanceOf(address)", (AERO,), "uint")
    add("wmtx.balanceOf.hydrex", WMTX, "balanceOf(address)", (HYDREX,), "uint")
    add("aerodrome.token0", AERO, "token0()", (), "address")
    add("aerodrome.token1", AERO, "token1()", (), "address")
    add("aerodrome.getReserves", AERO, "getReserves()", (), "uints")
    add("aerodrome.factory", AERO, "factory()", (), "address")
    add("aerodrome.totalSupply", AERO, "totalSupply()", (), "uint")
    add("weth.balanceOf.aerodrome", "0x4200000000000000000000000000000000000006", "balanceOf(address)", (AERO,), "uint")
    # Flashloan provider probes (Base)
    AAVE = "0xA238Dd80C259a72e81d7e4664a9801593F98d1c5"
    BAL = "0xBA12222222228d8Ba445958a75a0704d566BF2C8"
    MORPHO = "0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb"
    WETH = "0x4200000000000000000000000000000000000006"
    UNI3F = "0x33128a8fC17869897dcE68Ed026d694621f6FDfD"
    USDC = "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
    AERO_FACTORY = "0x420DD381b31aEf6683db6B902084cB0FFECe40Da"
    for nm,addr in [("aave_pool",AAVE),("balancer_vault",BAL),("morpho_blue",MORPHO),("uni_v3_factory",UNI3F)]:
        c = rpc_raw("eth_getCode",[addr,pin_hex])
        code[nm] = {"address":addr,"bytes":(len(c)-2)//2,"codehash":keccak_hex(c)}
    add("aave.getConfiguration.WETH", AAVE, "getConfiguration(address)", (WETH,), "uint")
    add("aave.getConfiguration.WMTX", AAVE, "getConfiguration(address)", (WMTX,), "uint")
    add("aave.FLASHLOAN_PREMIUM_TOTAL", AAVE, "FLASHLOAN_PREMIUM_TOTAL()", (), "uint")
    add("aave.getReserveData.WETH.raw", AAVE, "getReserveData(address)", (WETH,), "raw")
    add("aave_weth_atoken.WETH.balance", WETH, "balanceOf(address)", ("0xD4a0e0b9149BCee3C920d2E00b5dE09138fd8bb7",), "uint")
    add("balancer.WMTX.balance", WMTX, "balanceOf(address)", (BAL,), "uint")
    add("balancer.WETH.balance", WETH, "balanceOf(address)", (BAL,), "uint")
    add("balancer.flashLoanFeePct", "0xce88686553686DA562CE7Cea497CE749DA109f9F", "getFlashLoanFeePercentage()", (), "uint")
    add("morpho.WMTX.balance", WMTX, "balanceOf(address)", (MORPHO,), "uint")
    add("morpho.WETH.balance", WETH, "balanceOf(address)", (MORPHO,), "uint")
    uni_pool_3000 = call(UNI3F, "getPool(address,address,uint24)", (WMTX, WETH, 3000), pin_hex)[0]
    add("uni3.getPool.WMTX.WETH.3000", UNI3F, "getPool(address,address,uint24)", (WMTX, WETH, 3000), "address")
    add("uni3.getPool.WMTX.USDC.3000", UNI3F, "getPool(address,address,uint24)", (WMTX, USDC, 3000), "address")
    add("aerodrome.factory.getFee.volatile", AERO_FACTORY, "getFee(address,bool)", (AERO, False), "uint")
    up = dec_addr(uni_pool_3000)
    if up and up != "0x0000000000000000000000000000000000000000":
        add("uni3_pool.WMTX.balance", WMTX, "balanceOf(address)", (up,), "uint")
        add("uni3_pool.WETH.balance", WETH, "balanceOf(address)", (up,), "uint")
        add("uni3_pool.token0", up, "token0()", (), "address")
        add("uni3_pool.token1", up, "token1()", (), "address")
        add("uni3_pool.fee", up, "fee()", (), "uint")
        add("uni3_pool.liquidity", up, "liquidity()", (), "uint")

    # external snapshots
    price = fetch_json("https://coins.llama.fi/prices/current/base:0x3e31966d4f81C72D2a55310A6365A56A4393E98D", "prices_defillama.json")
    dex = fetch_json("https://api.dexscreener.com/latest/dex/tokens/0x3e31966d4f81C72D2a55310A6365A56A4393E98D", "exit_liquidity_dexscreener.json")

    out = {
        "chain": "Base", "chain_id": chain_id, "pinned_block": pin,
        "block_header": header,
        "gas_price_wei": dec_uint(gas_price),
        "max_priority_fee_wei": dec_uint(priority),
        "code": code,
        "calls": calls,
        "prices": price,
        "dex_pairs_count": len(dex.get("pairs") or []),
    }
    with open(os.path.join(OUT,"raw_base_state_pin.json"),"w") as f:
        json.dump(out, f, indent=1)
    print(json.dumps({
        "pin":pin,"hash":header["hash"],"timestamp":int(header["timestamp"],16),
        "baseFee":int(header["baseFeePerGas"],16) if header.get("baseFeePerGas") else None,
        "gasPrice":out["gas_price_wei"],
        "testnet_balances": calls["wmtx.balanceOf.testnet"]["decoded"],
        "totalStake": calls["testnet.totalStake"]["decoded"],
        "currentTime": calls["testnet.getCurrentTimePublic"]["decoded"],
        "paused": calls["testnet.paused"]["decoded"],
        "codehashes": {k:(v["bytes"],v["codehash"]) for k,v in code.items()},
        "call_decoded": {k:v["decoded"] for k,v in calls.items()},
        "price": price["coins"]["base:0x3e31966d4f81C72D2a55310A6365A56A4393E98D"],
        "dex_pairs":[{"dex":p["dexId"],"pair":p["pairAddress"],"liquidity_usd":p.get("liquidity",{}).get("usd"),"priceUsd":p.get("priceUsd")} for p in dex.get("pairs") or []]
    }, indent=1))

if __name__ == "__main__":
    main()
