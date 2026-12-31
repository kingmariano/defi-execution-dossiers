#!/usr/bin/env python3
"""EX-423 live-state collector. Read-only JSON-RPC at the dossier pin and fresh pin.
Saves raw request/response pairs. No keys, no signing, no broadcast."""
import json, sys, os, hashlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rpclib import RPC, keccak, sel, addrword, word

URL = "https://bsc-mainnet.public.blastapi.io"
RPC_FALLBACK = "https://bsc-rpc.publicnode.com"
JADE = "0x7ad7242A99F21aa543F9650A56D141C57e4F6081"
BUSD = "0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56"
USDT = "0x55d398326f99059fF775485246999027B3197955"
REDEEM = "0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD"
IMPL = "0x06f43796d0193c3949921cb904a26bab558636db"
PROXY_ADMIN = "0x5731889731ecb3718ffa0f3e072ed552845cd0aa"
ROUTER = "0x10ED43C718714eb63d5aA57B78B54704E256024E"
FACTORY = "0xcA143Ce32Fe78f1f7019d7d551a6402fC5350c73"
WBNB = "0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c"
PAIR_JW = "0x73a348Ef3BBd14bDB98bE1f92891582251AC4f45"
PAIR_JB = "0x46503d91D7a41FCbDC250E84ceE9D457d082D7b4"
PAIR_WU = "0x16b9a82891338f9ba80e2d6970fdda79d1eb0dae"
PAIR_BU = "0x7efaef62fddcca950418312c6c91aef321375a00"
PIN_DOSSIER = 142435000
PIN_FRESH = 142463548

def hx(n): return hex(n)

class Collector:
    def __init__(self, url):
        self.rpc = RPC(url)
        self.url = url
        self.log = []
    def call(self, method, params):
        res = self.rpc.call(method, params)
        self.log.append({"method": method, "params": params, "result": res})
        return res
    def eth_call(self, to, data, blk):
        r = self.call("eth_call", [{"to": to, "data": data}, hx(blk)])
        return r
    def uint(self, to, sig, blk):
        r = self.eth_call(to, "0x" + sel(sig), blk)
        return None if r in (None, "0x") else int(r, 16)
    def addr(self, to, sig, blk):
        r = self.eth_call(to, "0x" + sel(sig), blk)
        return None if r in (None, "0x") else "0x" + r[-40:]
    def bal(self, tok, holder, blk):
        return int(self.eth_call(tok, "0x" + sel("balanceOf(address)") + addrword(holder), blk), 16)
    def reserves(self, pair, blk):
        r = self.eth_call(pair, "0x" + sel("getReserves()"), blk)
        h = r[2:]
        t0 = self.addr(pair, "token0()", blk)
        t1 = self.addr(pair, "token1()", blk)
        return {"token0": t0, "token1": t1, "reserve0": int(h[0:64], 16), "reserve1": int(h[64:128], 16), "blockTimestampLast": int(h[128:192], 16)}

def collect_block(c, blknum):
    blk = c.call("eth_getBlockByNumber", [hx(blknum), False])
    out = {"block": {"number": int(blk["number"], 16), "hash": blk["hash"], "timestamp": int(blk["timestamp"], 16),
                     "gasLimit": int(blk["gasLimit"], 16), "baseFeePerGas": blk.get("baseFeePerGas")},
           "gasPrice": int(c.call("eth_gasPrice", []), 16)}
    codes = {}
    for a, n in [(REDEEM, "JadeRedeem_proxy"), (IMPL, "JadeRedeem_impl"), (PROXY_ADMIN, "proxyAdmin"), (JADE, "JADE"), (BUSD, "BUSD"), (ROUTER, "PancakeRouterV2")]:
        code = c.call("eth_getCode", [a, hx(blknum)])
        raw = bytes.fromhex(code[2:]) if code and code != "0x" else b""
        codes[n] = {"address": a, "size": len(raw), "keccak256": keccak(raw).hex(), "sha256": hashlib.sha256(raw).hexdigest()}
    out["code"] = codes
    slot_impl = "0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"
    slot_admin = "0xb53127684a568b3173ae13b9f8a6016e243e63b6e8ee1178d6a717850b5d6103"
    out["eip1967"] = {"implementation": c.call("eth_getStorageAt", [REDEEM, slot_impl, hx(blknum)]),
                      "admin": c.call("eth_getStorageAt", [REDEEM, slot_admin, hx(blknum)])}
    out["config"] = {
        "jade": c.addr(REDEEM, "jade()", blknum),
        "stable": c.addr(REDEEM, "stable()", blknum),
        "jadePriceInUsd": c.uint(REDEEM, "jadePriceInUsd()", blknum),
        "priceDecimals": c.uint(REDEEM, "priceDecimals()", blknum),
        "vaultPct": c.uint(REDEEM, "vaultPct()", blknum),
        "burnVault": c.addr(REDEEM, "burnVault()", blknum),
        "burnWallet": c.addr(REDEEM, "burnWallet()", blknum),
        "owner_attempt": None,
    }
    try:
        out["config"]["owner_attempt"] = c.addr(REDEEM, "owner()", blknum)
    except Exception as e:
        out["config"]["owner_attempt"] = "call-failed: " + str(e)[:120]
    out["balances"] = {
        "redeem_BUSD": c.bal(BUSD, REDEEM, blknum),
        "redeem_JADE": c.bal(JADE, REDEEM, blknum),
        "redeem_USDT": c.bal(USDT, REDEEM, blknum),
        "redeem_BNB": int(c.call("eth_getBalance", [REDEEM, hx(blknum)]), 16),
        "JADE_totalSupply": c.uint(JADE, "totalSupply()", blknum),
        "JADE_decimals": c.uint(JADE, "decimals()", blknum),
        "BUSD_decimals": c.uint(BUSD, "decimals()", blknum),
        "pair_JADE_WBNB_JADE": c.bal(JADE, PAIR_JW, blknum),
        "pair_JADE_WBNB_WBNB": c.bal(WBNB, PAIR_JW, blknum),
    }
    out["pairs"] = {
        "JADE_WBNB": c.reserves(PAIR_JW, blknum),
        "JADE_BUSD": c.reserves(PAIR_JB, blknum),
        "WBNB_USDT": c.reserves(PAIR_WU, blknum),
        "BUSD_USDT": c.reserves(PAIR_BU, blknum),
    }
    # quotes
    def amounts_in(amount_out, path, blknum):
        data = "0x" + sel("getAmountsIn(uint256,address[])") + word(amount_out) + word(64) + word(len(path)) + "".join(addrword(a) for a in path)
        r = c.eth_call(ROUTER, data, blknum)
        words = [int(r[2+64*i:2+64*(i+1)], 16) for i in range(len(r[2:])//64)]
        return {"path": path, "words": words, "amountIn": words[2], "amountOut": words[-1]}
    def amounts_out(amount_in, path, blknum):
        data = "0x" + sel("getAmountsOut(uint256,address[])") + word(amount_in) + word(64) + word(len(path)) + "".join(addrword(a) for a in path)
        r = c.eth_call(ROUTER, data, blknum)
        words = [int(r[2+64*i:2+64*(i+1)], 16) for i in range(len(r[2:])//64)]
        return {"path": path, "words": words, "amountIn": words[2], "amountOut": words[-1]}
    redeem_bal = out["balances"]["redeem_BUSD"]
    jade_need = (redeem_bal * 100) // (835 * 10**9)
    out["quotes"] = {
        "redeem_BUSD_balance": redeem_bal,
        "jade_need_raw": jade_need,
        "expected_stable_out_raw": (jade_need * 835 * 10**9) // 100,
        "residual_after_max_redeem_raw": redeem_bal - ((jade_need * 835 * 10**9) // 100),
        "buy_JADE_via_WBNB": amounts_in(jade_need, [WBNB, JADE], blknum),
        "buy_JADE_via_BUSD": amounts_in(jade_need, [BUSD, JADE], blknum),
        "sell_BUSD_to_USDT_direct": amounts_out(redeem_bal, [BUSD, USDT], blknum) if redeem_bal > 0 else None,
        "sell_BUSD_to_USDT_via_WBNB": amounts_out(redeem_bal, [BUSD, WBNB, USDT], blknum) if redeem_bal > 0 else None,
        "sell_JADE_to_WBNB_probe_1e9": amounts_out(10**9, [JADE, WBNB], blknum),
    }
    return out

def main():
    c = Collector(URL)
    fresh = collect_block(c, PIN_FRESH)
    fresh_log = c.log
    c2 = Collector(URL)
    pin = collect_block(c2, PIN_DOSSIER)
    pin_log = c2.log
    base = os.path.dirname(os.path.abspath(__file__))
    raw_fresh = {"rpc_endpoint_label": "BSC archive RPC via env-configured public endpoint (blastapi public)", "pin_block": PIN_FRESH, "state": fresh, "raw_calls": fresh_log}
    raw_pin = {"rpc_endpoint_label": "BSC archive RPC via env-configured public endpoint (blastapi public)", "pin_block": PIN_DOSSIER, "state": pin, "raw_calls": pin_log}
    json.dump(raw_fresh, open(os.path.join(base, "raw_state_fresh.json"), "w"), indent=1)
    json.dump(raw_pin, open(os.path.join(base, "raw_state_pin.json"), "w"), indent=1)
    print("fresh BUSD", fresh["balances"]["redeem_BUSD"], "pin BUSD", pin["balances"]["redeem_BUSD"])
    print("fresh impl slot", fresh["eip1967"]["implementation"], "pin", pin["eip1967"]["implementation"])
    print("fresh JADE/WBNB reserves", fresh["pairs"]["JADE_WBNB"]["reserve0"], fresh["pairs"]["JADE_WBNB"]["reserve1"])
    print("fresh WBNB/USDT", fresh["pairs"]["WBNB_USDT"]["reserve0"], fresh["pairs"]["WBNB_USDT"]["reserve1"])
    print("quote buy WBNB", fresh["quotes"]["buy_JADE_via_WBNB"])
    print("quote sell direct", fresh["quotes"]["sell_BUSD_to_USDT_direct"])
    print("config", fresh["config"])
    print("gasPrice", fresh["gasPrice"], "pin gas", pin["gasPrice"])

if __name__ == "__main__":
    main()
