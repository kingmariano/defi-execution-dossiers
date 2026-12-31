#!/usr/bin/env python3
"""Read-only live-state evidence collector for EX-200 RobinIndex (Robinhood Chain).
No signing, no broadcast. All calls pinned to one fresh block.
"""
import json, os, time
import requests
from eth_utils import keccak

RPC = os.environ.get("RH_RPC", "https://rpc.mainnet.chain.robinhood.com")
OUT = os.path.dirname(os.path.abspath(__file__))

def rpc(method, params, url=None):
    r = requests.post(url or RPC, json={"jsonrpc": "2.0", "id": 1, "method": method, "params": params}, timeout=40)
    return r.json()

def sel(sig):
    return "0x" + keccak(text=sig).hex()[:8]

def enc_addr(a):
    return "0" * 24 + a[2:].lower()

def enc_u256(x):
    return hex(int(x))[2:].rjust(64, "0")

def call(to, data, bh):
    return rpc("eth_call", [{"to": to, "data": data}, bh])

def dec_str(r):
    if "result" not in r or len(r["result"]) < 66:
        return None
    b = bytes.fromhex(r["result"][2:])
    off = int.from_bytes(b[:32], "big")
    ln = int.from_bytes(b[off:off+32], "big")
    return b[off+32:off+32+ln].decode(errors="replace")

def dec_u(r):
    return int(r["result"], 16) if "result" in r and r["result"] not in ("0x", None) else None

def dec_arr_addrs(r):
    if "result" not in r or len(r["result"]) < 130:
        return []
    b = bytes.fromhex(r["result"][2:])
    off = int.from_bytes(b[:32], "big")
    ln = int.from_bytes(b[off:off+32], "big")
    return ["0x" + b[off+32+i*32+12:off+32+i*32+32].hex() for i in range(ln)]

def main():
    raw = {"pinned_at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
    latest = rpc("eth_getBlockByNumber", ["latest", False])["result"]
    pin = int(latest["number"], 16)
    hdr = rpc("eth_getBlockByNumber", [hex(pin), False])["result"]
    BH = hex(pin)
    raw["pin"] = {"block": pin, "block_hex": BH, "hash": hdr["hash"],
                  "timestamp": int(hdr["timestamp"], 16),
                  "timestamp_iso": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(int(hdr["timestamp"], 16))),
                  "baseFeePerGas": int(hdr["baseFeePerGas"], 16) if hdr.get("baseFeePerGas") else None,
                  "l1BlockNumber": hdr.get("l1BlockNumber")}
    raw["chainId"] = int(rpc("eth_chainId", [])["result"], 16)
    raw["gasPrice"] = int(rpc("eth_gasPrice", [])["result"], 16)

    VAULT = "0xc3ce9C84E9E012A32dFf7B7B0E2d44A30A96477e"
    REG = "0x6b61Aa9576Eb6Cbb19ac6aB350519Ac37f9CCE79"
    RBDX = "0x1914C83bc4E8bB36EB8eaA36f866969Fd2252030"
    MSFT = "0xe93237C50D904957Cf27E7B1133b510C669c2e74"
    NVDA = "0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC"
    DEV = "0xe7Ed117fd5a77030AA17Eeec749e9f9b0669e9e5"
    SAFE = "0x904B8B54b3734C2Bb0E26b06ab41E1d22a459eF8"

    addrs = {"vault": VAULT, "registry": REG, "rbdx": RBDX, "msft": MSFT, "nvda": NVDA,
             "dev": DEV, "safe": SAFE,
             "v4_poolmanager": "0x8366a39CC670B4001A1121B8F6A443A643e40951",
             "v4_stateview": "0xF3334192d15450CdD385c8B70e03f9A6bD9E673b",
             "v4_quoter": "0x8dc178efb8111bb0973dd9d722ebeff267c98f94",
             "v3_quoter": "0x33e885ed0ec9bf04ecfb19341582aadcb4c8a9e7",
             "v3_msft_usdg_pool": "0xeb60bCD1D920ad6E102690CCFC6fB488899E1510",
             "weth": "0x0bd7d308f8e1639fab988df18a8011f41eacad73",
             "usdg": "0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168",
             "spy": "0x117cc2133c37B721F49dE2A7a74833232B3B4C0C"}
    raw["code"] = {}
    for k, a in addrs.items():
        if k in ("dev", "safe", "weth", "usdg", "spy"):
            continue
        code = rpc("eth_getCode", [a, BH]).get("result", "0x")
        raw["code"][k] = {"address": a, "size": (len(code)-2)//2,
                          "keccak": "0x" + keccak(bytes.fromhex(code[2:])).hex() if code.startswith("0x") and len(code) > 2 else None}

    raw["vault"] = {
        "nav": call(VAULT, sel("nav()"), BH),
        "rebateReserve": call(VAULT, sel("rebateReserve()"), BH),
        "indexPrice": call(VAULT, sel("indexPrice()"), BH),
        "totalSupply": call(RBDX, sel("totalSupply()"), BH),
        "heldTokensList": call(VAULT, sel("heldTokensList()"), BH),
        "devFeeBps": call(VAULT, sel("devFeeBps()"), BH),
        "rebateFundingBps": call(VAULT, sel("rebateFundingBps()"), BH),
        "maxWeightFeeBps": call(VAULT, sel("maxWeightFeeBps()"), BH),
        "mintRedeemCooldown": call(VAULT, sel("mintRedeemCooldown()"), BH),
        "paused": call(VAULT, sel("paused()"), BH),
        "devTreasury": call(VAULT, sel("devTreasury()"), BH),
        "rbdx": call(VAULT, sel("rbdx()"), BH),
        "registry": call(VAULT, sel("registry()"), BH),
        "msft_balance_vault": call(MSFT, sel("balanceOf(address)") + enc_addr(VAULT), BH),
        "nvda_balance_vault": call(NVDA, sel("balanceOf(address)") + enc_addr(VAULT), BH),
        "rbdx_balance_vault": call(RBDX, sel("balanceOf(address)") + enc_addr(VAULT), BH),
        "rbdx_balance_dead": call(RBDX, sel("balanceOf(address)") + enc_addr("0x000000000000000000000000000000000000dEaD"), BH),
    }
    raw["vault_parsed"] = {
        "nav": dec_u(raw["vault"]["nav"]),
        "rebateReserve": dec_u(raw["vault"]["rebateReserve"]),
        "indexPrice": dec_u(raw["vault"]["indexPrice"]),
        "totalSupply": dec_u(raw["vault"]["totalSupply"]),
        "heldTokens": dec_arr_addrs(raw["vault"]["heldTokensList"]),
        "devFeeBps": dec_u(raw["vault"]["devFeeBps"]),
        "rebateFundingBps": dec_u(raw["vault"]["rebateFundingBps"]),
        "maxWeightFeeBps": dec_u(raw["vault"]["maxWeightFeeBps"]),
        "mintRedeemCooldown": dec_u(raw["vault"]["mintRedeemCooldown"]),
        "paused": dec_u(raw["vault"]["paused"]),
        "msft_balance_vault": dec_u(raw["vault"]["msft_balance_vault"]),
        "nvda_balance_vault": dec_u(raw["vault"]["nvda_balance_vault"]),
        "rbdx_balance_vault": dec_u(raw["vault"]["rbdx_balance_vault"]),
    }
    raw["registry"] = {
        "msft_price": call(REG, sel("priceOf(address)") + enc_addr(MSFT), BH),
        "nvda_price": call(REG, sel("priceOf(address)") + enc_addr(NVDA), BH),
        "msft_target": call(REG, sel("targetWeightOf(address)") + enc_addr(MSFT), BH),
        "nvda_target": call(REG, sel("targetWeightOf(address)") + enc_addr(NVDA), BH),
        "msft_listed": call(REG, sel("isListed(address)") + enc_addr(MSFT), BH),
        "nvda_listed": call(REG, sel("isListed(address)") + enc_addr(NVDA), BH),
        "assetList": call(REG, sel("getAssetList()"), BH),
        "msft_asset": call(REG, sel("assets(address)") + enc_addr(MSFT), BH),
        "nvda_asset": call(REG, sel("assets(address)") + enc_addr(NVDA), BH),
    }
    raw["registry_parsed"] = {k: (dec_u(v) if k not in ("msft_listed", "nvda_listed") else (v.get("result") not in ("0x", None) and int(v["result"],16) != 0))
                              for k, v in raw["registry"].items() if k not in ("assetList", "msft_asset", "nvda_asset")}
    raw["registry_parsed"]["assetList"] = dec_arr_addrs(raw["registry"]["assetList"])

    # Chainlink feeds
    feeds = {"msft": "0x45C3C877C15E6BA2EBB19eA114Ea508d14C1Af2E", "nvda": "0x379EC4f7C378F34a1B47E4F3cbeBCbAC3E8E9F15"}
    raw["feeds"] = {}
    for k, f in feeds.items():
        raw["feeds"][k] = {
            "latestRoundData": call(f, sel("latestRoundData()"), BH),
            "decimals": call(f, sel("decimals()"), BH),
        }

    # roles / safe
    raw["roles"] = {
        "vault_default_safe": call(VAULT, sel("hasRole(bytes32,address)") + enc_u256(0) + enc_addr(SAFE), BH),
        "vault_param_safe": call(VAULT, sel("hasRole(bytes32,address)") + "0x" + keccak(text="PARAM_ADMIN_ROLE").hex() + enc_addr(SAFE), BH),
        "vault_default_deployer": call(VAULT, sel("hasRole(bytes32,address)") + enc_u256(0) + enc_addr(DEV), BH),
        "reg_default_safe": call(REG, sel("hasRole(bytes32,address)") + enc_u256(0) + enc_addr(SAFE), BH),
        "reg_default_deployer": call(REG, sel("hasRole(bytes32,address)") + enc_u256(0) + enc_addr(DEV), BH),
        "safe_threshold": call(SAFE, sel("getThreshold()"), BH),
        "safe_owners": call(SAFE, sel("getOwners()"), BH),
        "safe_modules": call(SAFE, sel("getModulesPaginated(address,uint256)") + enc_addr("0x0000000000000000000000000000000000000001") + enc_u256(50), BH),
        "safe_nonce": call(SAFE, sel("nonce()"), BH),
    }
    raw["safe_owners_parsed"] = dec_arr_addrs(raw["roles"]["safe_owners"])

    # PoolManager balances (flash-loan liquidity)
    PM = addrs["v4_poolmanager"]
    raw["v4_poolmanager_state"] = {
        "code_size": raw["code"]["v4_poolmanager"]["size"],
        "msft_balance": call(MSFT, sel("balanceOf(address)") + enc_addr(PM), BH),
        "nvda_balance": call(NVDA, sel("balanceOf(address)") + enc_addr(PM), BH),
        "usdg_balance": call(addrs["usdg"], sel("balanceOf(address)") + enc_addr(PM), BH),
        "spy_balance": call(addrs["spy"], sel("balanceOf(address)") + enc_addr(PM), BH),
        "weth_balance": call(addrs["weth"], sel("balanceOf(address)") + enc_addr(PM), BH),
        "eth_balance": rpc("eth_getBalance", [PM, BH]),
    }

    # v4 pools from live DexScreener pair ids + known keys
    v4_pools = {
        "MSFT_SPY_0.03pct": "0x18074ca08154f613c70444ef22793ff1875e9bdc92bab25a5ee0f39107c77258",
        "MSFT_USDG_0.3pct_v4_a": "0x9194a557b6a6bb2236b49ea7e2bbccec5d3eeb705aef00903be4b3de1d949579",
        "SPY_USDG_0.01pct_v4_deep": "0xfe2a80bb5618fd14984b92ca6d45bf5ba67443ddb1435e28b2e48df2fc1526cd",
        "MSFT_ETH_v4": "0x34147f36f89c42a67f77601e612abdb1bd40869e53e8d0edd19705ae0499192d",
        "MSFT_USDG_v4_fee005": "0xaa38841efd9536cb643b491414d31e09030d2226721447158ac1067095f56008",
        "MSFT_USDG_v4_b": "0x60d7f37d3ed19eec728db0208d45d5191490513438932126608660952aaa078f",
    }
    SV = addrs["v4_stateview"]
    raw["v4_pools"] = {}
    for name, pid in v4_pools.items():
        raw["v4_pools"][name] = {
            "poolId": pid,
            "slot0": call(SV, sel("getSlot0(bytes32)") + pid[2:], BH),
            "liquidity": call(SV, sel("getLiquidity(bytes32)") + pid[2:], BH),
        }

    # v3 pool reads
    p3 = addrs["v3_msft_usdg_pool"]
    raw["v3_msft_usdg"] = {
        "token0": call(p3, sel("token0()"), BH),
        "token1": call(p3, sel("token1()"), BH),
        "fee": call(p3, sel("fee()"), BH),
        "liquidity": call(p3, sel("liquidity()"), BH),
        "slot0": call(p3, sel("slot0()"), BH),
        "msft_balance": call(MSFT, sel("balanceOf(address)") + enc_addr(p3), BH),
        "usdg_balance": call(addrs["usdg"], sel("balanceOf(address)") + enc_addr(p3), BH),
    }

    # v3 QuoterV2 exact quote: sell 28,116,197,927,805,238 raw MSFT -> USDG (fee 3000)
    Q = addrs["v3_quoter"]
    amt = 28116197927805238
    quote_cd = (sel("quoteExactInputSingle(address,address,uint256,uint24,uint160)") + enc_addr(MSFT) + enc_addr(addrs["usdg"])
                + enc_u256(amt) + enc_u256(3000) + enc_u256(0))
    raw["v3_quote_sell_msft_out"] = call(Q, quote_cd, BH)

    # v3 QuoterV2 exact quote: buy MSFT with 12.9 USDG? exact output not input; quote input 13.1 USDG -> MSFT
    buy_cd = (sel("quoteExactInputSingle(address,address,uint256,uint24,uint160)") + enc_addr(addrs["usdg"]) + enc_addr(MSFT)
              + enc_u256(13_100_000) + enc_u256(3000) + enc_u256(0))
    raw["v3_quote_buy_msft_in"] = call(Q, buy_cd, BH)

    # token metadata
    raw["tokens"] = {}
    for name, a in [("msft", MSFT), ("nvda", NVDA), ("rbdx", RBDX), ("usdg", addrs["usdg"]), ("spy", addrs["spy"])]:
        raw["tokens"][name] = {
            "name": call(a, sel("name()"), BH),
            "symbol": call(a, sel("symbol()"), BH),
            "decimals": call(a, sel("decimals()"), BH),
            "totalSupply": call(a, sel("totalSupply()"), BH),
        }

    with open(os.path.join(OUT, "live_state_pinned.json"), "w") as f:
        json.dump(raw, f, indent=2)
    print(json.dumps({"pin": raw["pin"], "chainId": raw["chainId"], "gasPrice": raw["gasPrice"],
                      "code": {k: v["keccak"] for k, v in raw["code"].items()},
                      "vault_parsed": {k: v for k, v in raw["vault_parsed"].items() if k != "heldTokens"},
                      "heldTokens": raw["vault_parsed"]["heldTokens"],
                      "registry_parsed": raw["registry_parsed"],
                      "pm_msft_bal": dec_u(raw["v4_poolmanager_state"]["msft_balance"]),
                      "v3_quote_out": raw["v3_quote_sell_msft_out"]}, indent=2))

if __name__ == "__main__":
    main()
