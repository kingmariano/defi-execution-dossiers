#!/usr/bin/env python3
"""Read-only live-state collector for EX-418 (XANA WXETA, Ethereum).
Saves raw JSON-RPC responses and external API snapshots to the evidence folder.
Usage: ETH_RPC=<ethereum rpc> [PINNED_BLOCK=...] python3 collect_live_state.py
No transaction is signed or broadcast."""
import json, os, subprocess, urllib.request
from Crypto.Hash import keccak

RPC = os.environ.get("ETH_RPC", "https://ethereum-rpc.publicnode.com")
OUT = os.path.dirname(os.path.abspath(__file__))

DIAMOND = "0xf9670d8720b8b2150c380452328a53D243A3cbf2"
FACET   = "0x3802a712d24eabcfd825fc4dd508abc01e75753e"
PAIR    = "0x36f650ce22c00308c0de01915a7d86e8eb2acfcf"
USDT    = "0xdAC17F958D2ee523a2206206994597C13D831ec7"
WETH    = "0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2"
WXETA_OWNER = "0xcCfe064D2f51e83b99c666c33091ABDbE81344d8"
BRIDGE  = "0x86108e466a7d5c2a678815a47862881f9370b181"
BRIDGE_FACET = "0x15b3681a63085950798923eb233715e468c9c222"
AAVE    = "0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2"
BAL     = "0xBA12222222228d8Ba445958a75a0704d566BF2C8"
MORPHO  = "0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb"
DUMMY   = "0x000000000000000000000000000000000000dEaD"

# BSC sibling (verified through BSC_RPC)
BSC_RPC = os.environ.get("BSC_RPC", "https://bsc-rpc.publicnode.com")
BSC_DIAMOND = "0x05c2dD9cf547C6cCCF91245346E6E1BC9926cae7"
BSC_PAIR = "0xf5a32e5e54a771b9d3c853143db74449b721c03b"

def make_rpc(url):
    def rpc(method, params):
        body = json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode()
        req = urllib.request.Request(url, data=body, headers={"Content-Type":"application/json","User-Agent":"Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read())
    return rpc

rpc_eth = make_rpc(RPC)
rpc_bsc = make_rpc(BSC_RPC)

def raw(rpcf, method, params):
    r = rpcf(method, params)
    if r.get("error"):
        raise RuntimeError(f"{method} {params}: {r['error']}")
    return r["result"]

def calldata(sig, args=()):
    return subprocess.check_output(["cast","calldata",sig,*[str(a).lower() if isinstance(a,bool) else str(a) for a in args]], text=True).strip()

def keccak_hex(hexstr):
    h = keccak.new(digest_bits=256); h.update(bytes.fromhex(hexstr[2:])); return "0x"+h.hexdigest()

def dec_uint(h): return int(h,16) if h and h!="0x" else None
def dec_addr(h): return "0x"+h[-40:] if h and h!="0x" else None
def dec_bool(h): return bool(int(h,16)) if h and h!="0x" else None
def dec_string(h):
    b=bytes.fromhex(h[2:])
    if len(b)<64: return ""
    off=int.from_bytes(b[:32],"big"); ln=int.from_bytes(b[off:off+32],"big")
    return b[off+32:off+32+ln].decode("utf-8","replace")

def fetch_json(url, outname):
    req = urllib.request.Request(url, headers={"User-Agent":"Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        data = json.loads(r.read())
    with open(os.path.join(OUT, outname), "w") as f: json.dump(data, f, indent=1)
    return data

def main():
    chain_id = int(raw(rpc_eth,"eth_chainId",[]),16)
    latest = int(raw(rpc_eth,"eth_blockNumber",[]),16)
    pin = int(os.environ.get("PINNED_BLOCK", str(latest)))
    pin_hex = hex(pin)
    header = raw(rpc_eth,"eth_getBlockByNumber",[pin_hex,False])
    gas_price = raw(rpc_eth,"eth_gasPrice",[])
    priority = raw(rpc_eth,"eth_maxPriorityFeePerGas",[])

    def codeinfo(rpcf, addr, block="latest"):
        c = raw(rpcf,"eth_getCode",[addr,block])
        return {"address":addr,"bytes":(len(c)-2)//2,"codehash":keccak_hex(c)}

    code_eth = {
        "diamond": codeinfo(rpc_eth, DIAMOND, pin_hex),
        "facet": codeinfo(rpc_eth, FACET, pin_hex),
        "pair": codeinfo(rpc_eth, PAIR, pin_hex),
        "bridge_diamond": codeinfo(rpc_eth, BRIDGE, pin_hex),
        "bridge_facet": codeinfo(rpc_eth, BRIDGE_FACET, pin_hex),
        "aave_pool": codeinfo(rpc_eth, AAVE, pin_hex),
        "balancer_vault": codeinfo(rpc_eth, BAL, pin_hex),
        "morpho": codeinfo(rpc_eth, MORPHO, pin_hex),
    }
    # save runtime bytecode of facet for source/hash audit
    facet_code = raw(rpc_eth,"eth_getCode",[FACET, pin_hex])
    with open(os.path.join(OUT,"facet_runtime_code.hex"),"w") as f: f.write(facet_code+"\n")

    calls = {}
    def add(name, to, sig, args=(), kind="uint", rpcf=rpc_eth, block=pin_hex):
        data = calldata(sig, args)
        r = rpcf("eth_call", [{"to":to,"data":data}, block])
        if r.get("error"):
            calls[name] = {"to":to,"sig":sig,"args":list(args),"data":data,"error":r["error"]}
            return None
        rawres = r["result"]
        if kind=="uint": val=dec_uint(rawres)
        elif kind=="address": val=dec_addr(rawres)
        elif kind=="bool": val=dec_bool(rawres)
        elif kind=="string": val=dec_string(rawres)
        elif kind=="uints":
            b=bytes.fromhex(rawres[2:]); val=[int.from_bytes(b[i:i+32],"big") for i in range(0,len(b),32)]
        else: val=rawres
        calls[name] = {"to":to,"sig":sig,"args":list(args),"data":data,"raw_result":rawres,"decoded":val}
        return val

    def add_revert(name, to, sig, args=(), rpcf=rpc_eth, block=pin_hex, frm=DUMMY):
        data = calldata(sig, args)
        r = rpcf("eth_call", [{"from":frm,"to":to,"data":data}, block])
        calls[name] = {"to":to,"sig":sig,"args":list(args),"data":data,"from":frm,"error":r.get("error"),"raw_result":r.get("result")}

    # WXETA / diamond state
    add("diamond.owner", DIAMOND, "owner()", (), "address")
    add("diamond.totalSupply", DIAMOND, "totalSupply()", (), "uint")
    add("diamond.maxSupply", DIAMOND, "maxSupply()", (), "uint")
    add("diamond.name", DIAMOND, "name()", (), "string")
    add("diamond.symbol", DIAMOND, "symbol()", (), "string")
    add("diamond.decimals", DIAMOND, "decimals()", (), "uint")
    add("diamond.authorized.dummy", DIAMOND, "authorized(address)", (DUMMY,), "bool")
    add("diamond.balanceOf.owner", DIAMOND, "balanceOf(address)", (WXETA_OWNER,), "uint")
    add("diamond.balanceOf.pair", DIAMOND, "balanceOf(address)", (PAIR,), "uint")
    add("diamond.balanceOf.bridge", DIAMOND, "balanceOf(address)", (BRIDGE,), "uint")
    add("diamond.balanceOf.dummy", DIAMOND, "balanceOf(address)", (DUMMY,), "uint")
    add("diamond.facets.raw", DIAMOND, "facets()", (), "raw")
    add("diamond.facetAddress.initialize", DIAMOND, "facetAddress(bytes4)", ("0xfe4b84df",), "address")
    add("diamond.facetAddresses.raw", DIAMOND, "facetAddresses()", (), "raw")
    # live eth_call from dummy: initialize must succeed (missing initialized flag)
    init_call = add("diamond.initialize.eth_call_from_dummy", DIAMOND, "initialize(uint256)", ((1<<256)-1,), "raw")
    add_revert("diamond.mint.eth_call_from_dummy_EXXPECT_REVERT", DIAMOND, "mint(address,uint256)", (DUMMY, 10**18))

    # pair state
    add("pair.token0", PAIR, "token0()", (), "address")
    add("pair.token1", PAIR, "token1()", (), "address")
    add("pair.getReserves", PAIR, "getReserves()", (), "raw")
    add("pair.totalSupply", PAIR, "totalSupply()", (), "uint")
    add("pair.USDT.balance", USDT, "balanceOf(address)", (PAIR,), "uint")
    add("pair.WXETA.balance", DIAMOND, "balanceOf(address)", (PAIR,), "uint")
    add("usdt.decimals", USDT, "decimals()", (), "uint")
    add("usdt.symbol", USDT, "symbol()", (), "string")
    add("usdt.balanceOf.dummy", USDT, "balanceOf(address)", (DUMMY,), "uint")

    # bridge state
    add("bridge.wxeta", BRIDGE, "wxeta()", (), "address")
    add("bridge.owner", BRIDGE, "owner()", (), "address")
    add("bridge.minDeposit", BRIDGE, "minDeposit()", (), "uint")
    add("bridge.maxDeposit", BRIDGE, "maxDeposit()", (), "uint")
    add("bridge.chainId", BRIDGE, "chainId()", (), "uint")
    add_revert("bridge.initialize.eth_call_from_dummy_EXPECT_REVERT", BRIDGE, "initialize(address)", (DIAMOND,))
    add("bridge.facetAddress.initialize", BRIDGE, "facetAddress(bytes4)", ("0xc4d66de8",), "address")

    # flashloan / lending probes
    add("aave.config.WXETA", AAVE, "getConfiguration(address)", (DIAMOND,), "uint")
    add("aave.config.USDT", AAVE, "getConfiguration(address)", (USDT,), "uint")
    add("aave.config.WETH", AAVE, "getConfiguration(address)", (WETH,), "uint")
    add("aave.flashLoanPremiumTotal", AAVE, "FLASHLOAN_PREMIUM_TOTAL()", (), "uint")
    add("aave.getReserveData.USDT.raw", AAVE, "getReserveData(address)", (USDT,), "raw")
    add("balancer.WXETA.balance", DIAMOND, "balanceOf(address)", (BAL,), "uint")
    add("balancer.USDT.balance", USDT, "balanceOf(address)", (BAL,), "uint")
    add("balancer.flashFeeCollector.raw", BAL, "getProtocolFeesCollector()", (), "raw")
    add("morpho.WXETA.balance", DIAMOND, "balanceOf(address)", (MORPHO,), "uint")
    add("morpho.USDT.balance", USDT, "balanceOf(address)", (MORPHO,), "uint")

    # BSC sibling
    bsc_block = int(raw(rpc_bsc,"eth_blockNumber",[]),16)
    bsc = {"block": bsc_block}
    for nm,addr in [("diamond",BSC_DIAMOND),("pair",BSC_PAIR)]:
        bsc[nm] = codeinfo(rpc_bsc, addr)
    bsc_calls = {}
    def add_bsc(name, to, sig, args=(), kind="uint"):
        data = calldata(sig,args)
        r = rpc_bsc("eth_call",[{"to":to,"data":data},"latest"])
        if r.get("error"): bsc_calls[name]={"error":r["error"],"data":data}; return
        rawres=r["result"]
        if kind=="uint": val=dec_uint(rawres)
        elif kind=="address": val=dec_addr(rawres)
        elif kind=="bool": val=dec_bool(rawres)
        else: val=rawres
        bsc_calls[name]={"raw_result":rawres,"decoded":val,"data":data}
    add_bsc("facetAddress.initialize", BSC_DIAMOND, "facetAddress(bytes4)", ("0xfe4b84df",), "address")
    add_bsc("totalSupply", BSC_DIAMOND, "totalSupply()", (), "uint")
    add_bsc("maxSupply", BSC_DIAMOND, "maxSupply()", (), "uint")
    add_bsc("pair.token0", BSC_PAIR, "token0()", (), "address")
    add_bsc("pair.token1", BSC_PAIR, "token1()", (), "address")
    add_bsc("pair.getReserves", BSC_PAIR, "getReserves()", (), "raw")
    add_bsc("initialize.eth_call_from_dummy", BSC_DIAMOND, "initialize(uint256)", ((1<<256)-1,), "raw")

    # external snapshots
    price = fetch_json("https://coins.llama.fi/prices/current/ethereum:0xdac17f958d2ee523a2206206994597c13d831ec7,ethereum:0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2", "prices_defillama.json")
    dex = fetch_json("https://api.dexscreener.com/latest/dex/tokens/0xf9670d8720b8b2150c380452328a53D243A3cbf2", "exit_liquidity_dexscreener.json")
    gt = fetch_json("https://api.geckoterminal.com/api/v2/networks/eth/tokens/0xf9670d8720b8b2150c380452328a53D243A3cbf2/pools", "exit_liquidity_geckoterminal.json")

    out = {
        "chain":"Ethereum","chain_id":chain_id,"pinned_block":pin,"block_header":header,
        "gas_price_wei":dec_uint(gas_price),"max_priority_fee_wei":dec_uint(priority),
        "code":code_eth,"calls":calls,"bsc_sibling":{"block":bsc_block,"code":{k:v for k,v in bsc.items() if k!="block"},"calls":bsc_calls},
        "prices":price,"dex_pairs":dex.get("pairs"),
    }
    with open(os.path.join(OUT,"raw_eth_state_pin.json"),"w") as f: json.dump(out,f,indent=1)
    print(json.dumps({
        "pin":pin,"hash":header["hash"],"timestamp":int(header["timestamp"],16),
        "baseFee":int(header["baseFeePerGas"],16) if header.get("baseFeePerGas") else None,
        "gasPrice":out["gas_price_wei"],"priority":out["max_priority_fee_wei"],
        "codehashes":{k:(v["bytes"],v["codehash"]) for k,v in code_eth.items()},
        "key_decoded":{
            "totalSupply":calls["diamond.totalSupply"]["decoded"],
            "maxSupply":calls["diamond.maxSupply"]["decoded"],
            "owner":calls["diamond.owner"]["decoded"],
            "pairReserves":calls["pair.getReserves"]["raw_result"],
            "pairUSDT":calls["pair.USDT.balance"]["decoded"],
            "pairWXETA":calls["pair.WXETA.balance"]["decoded"],
            "initCall":calls["diamond.initialize.eth_call_from_dummy"]["raw_result"],
            "mintCallError":calls["diamond.mint.eth_call_from_dummy_EXXPECT_REVERT"]["error"],
            "facetAddressInit":calls["diamond.facetAddress.initialize"]["decoded"],
            "bridgeInitError":calls["bridge.initialize.eth_call_from_dummy_EXPECT_REVERT"]["error"],
            "aaveConfigWXETA":calls["aave.config.WXETA"]["decoded"],
            "balWXETA":calls["balancer.WXETA.balance"]["decoded"],
            "morphoWXETA":calls["morpho.WXETA.balance"]["decoded"],
            "bscFacetInit":bsc_calls["facetAddress.initialize"]["decoded"],
            "bscReserves":bsc_calls["pair.getReserves"]["raw_result"],
        },
        "prices":price,
    },indent=1))

if __name__=="__main__":
    main()
