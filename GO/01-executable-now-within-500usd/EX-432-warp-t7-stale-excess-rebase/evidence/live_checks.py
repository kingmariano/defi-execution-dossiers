#!/usr/bin/env python3
"""Fresh Polygon live-state read for EX-432 (Warp Earth Test7 t7 stale excessReserves).
Usage: RPC_URL_POLYGON=https://polygon.drpc.org PIN_BLOCK=99980754 python3 live_checks.py > fresh_state.json
Read-only JSON-RPC; no keys in URL; no signing/broadcast."""
import os, json, time, hashlib, urllib.request
from eth_abi import encode, decode
from eth_utils import keccak, to_checksum_address

URL = os.environ.get("RPC_URL_POLYGON", "https://polygon.drpc.org")
PIN = int(os.environ.get("PIN_BLOCK", "99980754"))

def rpc(method, params=None, block=None):
    payload = {"jsonrpc": "2.0", "id": 1, "method": method, "params": params or []}
    req = urllib.request.Request(URL, data=json.dumps(payload).encode(),
                                 headers={"content-type": "application/json", "user-agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        out = json.loads(r.read())
    if "error" in out:
        raise RuntimeError(f"{method}: {out['error']}")
    return out["result"]

def sel(sig): return "0x" + keccak(text=sig)[:4].hex()

def call(to, sig, args=(), types=None, block=PIN):
    data = sel(sig)
    if args:
        in_types = []
        for a in args:
            if isinstance(a, str) and a.startswith("0x") and len(a) == 42: in_types.append("address")
            elif isinstance(a, int): in_types.append("uint256")
            else: in_types.append("bytes")
        data += encode(in_types, args).hex()
    raw = rpc("eth_call", [{"to": to, "data": data}, hex(block)])
    val = None
    if types: val = list(decode(types, bytes.fromhex(raw[2:])))
    return {"call": f"{to}.{sig}", "args": [str(x) for x in args], "raw": raw, "decoded": val}

IMPL_SLOT = "0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"
ADMIN_SLOT = "0x" + (keccak(text="eip1967.proxy.admin").hex()[-64:])
ADMIN_SLOT = hex(int(keccak(text="eip1967.proxy.admin").hex(), 16) - 1)

ADDRS = {
  "t7_token_proxy": "0x74F2FdE099061460ead6C04a6b374Cb739D2141e",
  "t7_token_impl": "0x60e2dd272ecbdc7c200807840aa69ca0d7257337",
  "t7_treasury_proxy": "0x278a9818A31A3ED59005D45ab6b635De46474C0E",
  "t7_treasury_impl": "0xd35beccd4e09d3f3a2e228a7f760b6c813b4018f",
  "t7_distributor_proxy": "0xE9adfB86532fD06f0f522B7f570a4da01f2Bf3d1",
  "t7_distributor_impl": "0x8ffcd9d2546058f18ce4fad30ba9f5e7dc14b32e",
  "t7_staking_C": "0x196c3dde34a9a692f06387e39381feded86d123a",
  "t7_staking_C_impl": "0x05cc552f2a2625af2c64cf715f5b5b4f8a17808f",
  "t7_swarp_C": "0xdE1891303e13e55374870ADd3EbB3c3007524b05",
  "t7_staking_A": "0x3CF1AA14504Ded3C5bEfA80E367c43E6916fceDB",
  "t7_staking_B": "0xddea2f777c50575202486eb9fa6d2ded5ade9b39",
  "t7_staking_D": "0xe1f07068e0495a3f6d664c34f39b293ffd821417",
  "t7_pair_dai": "0x33CE2f3762705CEB9f7d2489a42819F74695A6c1",
  "t7_planets_proxy": "0x11066d990140083CD74d1F2B67ca7dfDae28aedB",
  "t7_marketplace_proxy": "0xa7349c994b9adb052fFB6aC01E019e95cfBe5309",
  "t7_parts_seller_proxy": "0x67b6f00a3F730e6008ce60deFfA873022aB6a8e8",
  "t7_parts_control": "0x65f5c18d9Fcc58794df58B6E58D47d9e360ED0D9",
  "t7_ship_control": "0x8CBb61F23F6deb465CA49097cB5732A9B9505CA3",
  "t7_ships_nft": "0xfe440939c8b2e8d59b21229e13fcf7f8cf260e6b",
  "dai_polygon": "0x8f3Cf7ad23Cd3CaDbD9735AFf958023239c6A063",
  "wpol": "0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270",
  "aave_pool": "0x794a61358D6845594F94dc1DB02A252b5b4814aD",
  "balancer_vault": "0xBA12222222228d8Ba445958a75a0704d566BF2C8",
  "uni_v3_factory": "0x1F98431c8aD98523631AE4a59f267346ea31F984",
  "sushi_factory": "0xc35DADB65012eC5796536bD9864eD8773aBc74C4",
  "quickswap_factory": "0x5757371414417b8C6CAad45bAeF941aBc7d3Ab32",
  "main_warp_token": "0x3F46a70adB395cddb81FF9bFE3B62aDae1B44816",
  "main_warp_treasury": "0x64a999BF3405f53074Fe5F89aCB09B5E9b35F5d7",
  "main_warp_pair": "0x2c9aed5b029dfd6b83c1214e528a276f41b8b527",
  "alt_treasury": "0x867537407b736d786022b4e0c3353757d12c81e1",
  "deployer": "0x9AfC2B8403145c24145E4b1A3ceFC00ebC16D983",
}

def main():
    latest = int(rpc("eth_blockNumber"), 16)
    block = rpc("eth_getBlockByNumber", [hex(PIN), False])
    ts = int(block["timestamp"], 16)
    out = {
        "rpc_env": "RPC_URL_POLYGON" if os.environ.get("RPC_URL_POLYGON") else "default_public https://polygon.drpc.org",
        "chain_id": int(rpc("eth_chainId"), 16),
        "pin_block": PIN,
        "latest_block_at_read": latest,
        "pin_block_hash": block["hash"],
        "pin_block_timestamp": ts,
        "pin_block_timestamp_iso": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(ts)),
        "now_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "eth_gasPrice_at_pin": int(rpc("eth_gasPrice"), 16),
        "baseFeePerGas_at_pin": int(block.get("baseFeePerGas", "0x0"), 16),
        "pin_block_header": block,
        "code": {},
        "proxy_slots": {},
        "calls": {},
    }
    for name, a in ADDRS.items():
        code = rpc("eth_getCode", [to_checksum_address(a), hex(PIN)])
        out["code"][name] = {"address": to_checksum_address(a), "size_bytes": (len(code)-2)//2,
                             "sha256": hashlib.sha256(bytes.fromhex(code[2:])).hexdigest()}
    for name in ["t7_token_proxy", "t7_treasury_proxy", "t7_distributor_proxy", "t7_staking_C", "t7_marketplace_proxy", "t7_parts_seller_proxy", "t7_planets_proxy"]:
        a = ADDRS[name]
        out["proxy_slots"][name] = {
            "impl": rpc("eth_getStorageAt", [a, IMPL_SLOT, hex(PIN)]),
            "admin": rpc("eth_getStorageAt", [a, ADMIN_SLOT, hex(PIN)]),
        }
    c = out["calls"]
    t7 = ADDRS["t7_token_proxy"]
    c["t7_totalSupply"] = call(t7, "totalSupply()", (), ["uint256"])
    c["t7_symbol"] = call(t7, "symbol()", (), ["string"])
    c["t7_decimals"] = call(t7, "decimals()", (), ["uint8"])
    c["t7_balance_poolC"] = call(t7, "balanceOf(address)", (ADDRS["t7_staking_C"],), ["uint256"])
    c["t7_balance_accounting_poolC"] = call(t7, "balanceOf(address)", (ADDRS["t7_staking_C"],), ["uint256"])
    c["t7_balance_poolA"] = call(t7, "balanceOf(address)", (ADDRS["t7_staking_A"],), ["uint256"])
    c["t7_balance_poolB"] = call(t7, "balanceOf(address)", (ADDRS["t7_staking_B"],), ["uint256"])
    c["t7_balance_poolD"] = call(t7, "balanceOf(address)", (ADDRS["t7_staking_D"],), ["uint256"])
    c["t7_excessReserves"] = call(ADDRS["t7_treasury_proxy"], "excessReserves()", (), ["uint256"])
    c["t7_totalReserves"] = call(ADDRS["t7_treasury_proxy"], "totalReserves()", (), ["uint256"])
    c["treasury_DAI_balance"] = call(ADDRS["dai_polygon"], "balanceOf(address)", (ADDRS["t7_treasury_proxy"],), ["uint256"])
    c["t7_pair_token0"] = call(ADDRS["t7_pair_dai"], "token0()", (), ["address"])
    c["t7_pair_token1"] = call(ADDRS["t7_pair_dai"], "token1()", (), ["address"])
    c["t7_pair_reserves"] = call(ADDRS["t7_pair_dai"], "getReserves()", (), ["uint112", "uint112", "uint32"])
    c["t7_pair_dai_balance"] = call(ADDRS["dai_polygon"], "balanceOf(address)", (ADDRS["t7_pair_dai"],), ["uint256"])
    c["poolC_paused"] = {"raw": rpc("eth_call", [{"to": ADDRS["t7_staking_C"], "data": "0x5c975abb"}, hex(PIN)])}
    c["poolC_sWARP"] = call(ADDRS["t7_staking_C"], "sWARP()", (), ["address"])
    c["poolC_owner"] = {"raw": rpc("eth_call", [{"to": ADDRS["t7_staking_C"], "data": "0x8da5cb5b"}, hex(PIN)])}
    c["poolC_swarp_supply"] = call(ADDRS["t7_swarp_C"], "totalSupply()", (), ["uint256"])
    c["planets_docked_28"] = call(ADDRS["t7_planets_proxy"], "getDockedInfo(uint256)", (28,), ["uint256", "uint256", "uint256"])
    c["planets_onPlanet_attacker2"] = call(ADDRS["t7_planets_proxy"], "onPlanet(address,uint256)", ("0x000000000000000000000000000000000000bEEF", 2), ["bool"])
    c["planets_planet2"] = call(ADDRS["t7_planets_proxy"], "getPlanetInfo(uint256)", (2,), ["(string,string,string,address,address,uint256,bool)"])
    c["marketplace_numberOfListedShips"] = call(ADDRS["t7_marketplace_proxy"], "numberOfListedShips()", (), ["uint256"])
    c["marketplace_getShips_0_4_raw"] = call(ADDRS["t7_marketplace_proxy"], "getShips(uint256,uint256)", (0, 4), None, PIN)
    c["marketplace_numberOfListedParts"] = call(ADDRS["t7_marketplace_proxy"], "numberOfListedParts()", (), ["uint256"])
    c["parts_counter"] = call(ADDRS["t7_parts_control"], "getCounter()", (), ["uint256"])
    c["parts_184_getPartInfo"] = call(ADDRS["t7_parts_control"], "getPartInfo(uint256)", (184,), ["uint256", "uint8"])
    c["parts_0_getPartInfo"] = call(ADDRS["t7_parts_control"], "getPartInfo(uint256)", (0,), ["uint256", "uint8"])
    # main Warp / alt treasury controls
    c["main_warp_totalSupply"] = call(ADDRS["main_warp_token"], "totalSupply()", (), ["uint256"])
    c["main_warp_treasury_excessReserves"] = call(ADDRS["main_warp_treasury"], "excessReserves()", (), ["uint256"])
    try:
        c["alt_treasury_excessReserves"] = call(ADDRS["alt_treasury"], "excessReserves()", (), ["uint256"])
    except Exception as e:
        c["alt_treasury_excessReserves"] = {"error": str(e)}
    c["main_warp_pair_reserves"] = call(ADDRS["main_warp_pair"], "getReserves()", (), ["uint112", "uint112", "uint32"])
    # flashloan / liquidity venue checks
    c["t7_balance_aave_pool"] = call(t7, "balanceOf(address)", (ADDRS["aave_pool"],), ["uint256"])
    c["t7_balance_balancer_vault"] = call(t7, "balanceOf(address)", (ADDRS["balancer_vault"],), ["uint256"])
    c["t7_uniV3_pools"] = {}
    for fee in [100, 500, 3000, 10000]:
        c["t7_uniV3_pools"][str(fee)] = call(ADDRS["uni_v3_factory"], "getPool(address,address,uint24)", (t7, ADDRS["dai_polygon"], fee), ["address"])
    c["t7_factory_pairs"] = {}
    for fname, faddr in [("sushi", ADDRS["sushi_factory"]), ("quickswap", ADDRS["quickswap_factory"])]:
        for tname, token in [("DAI", ADDRS["dai_polygon"]), ("WPOL", ADDRS["wpol"]), ("WETH", "0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619"), ("USDC", "0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359"), ("USDC.e", "0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174")]:
            c["t7_factory_pairs"][f"{fname}_{tname}"] = call(faddr, "getPair(address,address)", (t7, token), ["address"])
    print(json.dumps(out, indent=1))

if __name__ == "__main__":
    main()
