#!/usr/bin/env python3
"""EX-424 live-state collector (Kaia chain id 8217). Read-only JSON-RPC at dossier pin and fresh pin."""
import json, sys, os, hashlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rpclib import RPC, keccak, sel, addrword, word

URL = "https://archive-en.node.kaia.io"
KRNO = "0xD676e57Ca65b827fEb112AD81Ff738E7B6c1048d"
SKRNO = "0x6555F93f608980526B5cA79b3bE2d4EdadB5C562"
STAKING = "0x39281362641Da798De3801B23BFBA19155B57f13"
DIST = "0x9DeA4aCBD3DAa3807BfAF27d75E1D91f0CABad70"
TREAS = "0x03c812eE50e244909efE72e8c729976ACc5C16bb"
ROUTER = "0xe0fbB27D0E7F3a397A67a9d4864D4f4DD7cF8cB9"
WKLAY = "0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432"
PAIR = "0x193ce4066aebe1911feb03425d4312a7b6514081"
PIN_DOSSIER = 236453139
PIN_FRESH = 236467371

def hx(n): return hex(n)

class Collector:
    def __init__(self, url):
        self.rpc = RPC(url); self.log = []
    def call(self, method, params):
        res = self.rpc.call(method, params)
        self.log.append({"method": method, "params": params, "result": res})
        return res
    def eth_call(self, to, data, blk):
        return self.call("eth_call", [{"to": to, "data": data}, hx(blk)])
    def uint(self, to, sig, blk, args=""):
        r = self.eth_call(to, "0x" + sel(sig) + args, blk)
        return None if r in (None, "0x") else int(r[2:66], 16)
    def addr(self, to, sig, blk):
        r = self.eth_call(to, "0x" + sel(sig), blk)
        return None if r in (None, "0x") else "0x" + r[-40:]
    def bal(self, tok, holder, blk):
        return int(self.eth_call(tok, "0x" + sel("balanceOf(address)") + addrword(holder), blk), 16)

def enc_amounts(sig, amt, path, pool, blk, c):
    data = "0x"+sel(sig)+word(amt)+word(96)+word(192)+word(len(path))+"".join(addrword(a) for a in path)+word(len(pool))+"".join(addrword(a) for a in pool)
    r = c.eth_call(ROUTER, data, blk)
    words = [int(r[2+64*i:2+64*(i+1)], 16) for i in range((len(r)-2)//64)]
    return {"words": words, "amountIn": words[2], "amountOut": words[-1]}

def collect_block(c, blknum):
    blk = c.call("eth_getBlockByNumber", [hx(blknum), False])
    out = {"block": {"number": int(blk["number"],16), "hash": blk["hash"], "timestamp": int(blk["timestamp"],16), "gasLimit": int(blk["gasLimit"],16)},
           "gasPrice": int(c.call("eth_gasPrice", []), 16)}
    codes = {}
    for a,n in [(KRNO,"KRNO"),(SKRNO,"sKRNO"),(STAKING,"Staking"),(DIST,"Distributor"),(TREAS,"Treasury"),(PAIR,"KlaySwapPair"),(ROUTER,"UniversalRouter")]:
        code = c.call("eth_getCode", [a, hx(blknum)])
        raw = bytes.fromhex(code[2:])
        codes[n] = {"address": a, "size": len(raw), "keccak256": keccak(raw).hex(), "sha256": hashlib.sha256(raw).hexdigest()}
    out["code"] = codes
    out["state"] = {
        "KRNO_totalSupply": c.uint(KRNO, "totalSupply()", blknum),
        "KRNO_decimals": c.uint(KRNO, "decimals()", blknum),
        "sKRNO_totalSupply": c.uint(SKRNO, "totalSupply()", blknum),
        "sKRNO_decimals": c.uint(SKRNO, "decimals()", blknum),
        "sKRNO_index": c.uint(SKRNO, "index()", blknum),
        "sKRNO_circulatingSupply": c.uint(SKRNO, "circulatingSupply()", blknum),
        "Staking_KRNO_balance": c.bal(KRNO, STAKING, blknum),
        "Staking_sKRNO_balance": c.bal(SKRNO, STAKING, blknum),
        "Staking_warmupPeriod": c.uint(STAKING, "warmupPeriod()", blknum),
        "Staking_warmupContract": c.addr(STAKING, "warmupContract()", blknum),
        "Staking_epoch_raw": c.eth_call(STAKING, "0x"+sel("epoch()"), blknum),
        "Treasury_excessReserves": c.uint(TREAS, "excessReserves()", blknum),
        "Treasury_totalReserves": c.uint(TREAS, "totalReserves()", blknum),
        "Distributor_info0_raw": c.eth_call(DIST, "0x"+sel("info(uint256)")+word(0), blknum),
        "Distributor_info0_rate": c.uint(DIST, "info(uint256)", blknum, word(0)),
        "Distributor_nextRewardAt_2430": c.uint(DIST, "nextRewardAt(uint256)", blknum, word(2430)),
        "Staking_manager": c.addr(STAKING, "manager()", blknum),
        "Distributor_policy": c.addr(DIST, "policy()", blknum),
        "Treasury_manager": c.addr(TREAS, "manager()", blknum),
        "Pair_KLAY_native_balance": int(c.call("eth_getBalance", [PAIR, hx(blknum)]), 16),
        "Pair_KRNO_balance": c.bal(KRNO, PAIR, blknum),
        "Pair_getCurrentPool_raw": c.eth_call(PAIR, "0x"+sel("getCurrentPool()"), blknum),
    }
    out["quotes"] = {
        "getAmountsIn_3500KRNO_KLAYtoKRNO": enc_amounts("getAmountsIn(uint256,address[],address[])", 3500*10**9, [WKLAY, KRNO], ["0x0000000000000000000000000000000000000000"], blknum, c),
        "getAmountsOut_3500KRNO_KLAYtoKRNO": enc_amounts("getAmountsOut(uint256,address[],address[])", 3500*10**9, [WKLAY, KRNO], ["0x0000000000000000000000000000000000000000"], blknum, c),
        "getAmountsOut_7767794078414_KRNOtoKLAY_at_preState": enc_amounts("getAmountsOut(uint256,address[],address[])", 7767794078414, [KRNO, WKLAY], ["0x0000000000000000000000000000000000000000"], blknum, c),
    }
    return out

def main():
    c = Collector(URL)
    fresh = collect_block(c, PIN_FRESH); fresh_log = c.log
    c2 = Collector(URL)
    pin = collect_block(c2, PIN_DOSSIER); pin_log = c2.log
    base = os.path.dirname(os.path.abspath(__file__))
    json.dump({"rpc_endpoint_label": "Kaia archive RPC (public archive-en.node.kaia.io)", "pin_block": PIN_FRESH, "state": fresh, "raw_calls": fresh_log}, open(os.path.join(base,"raw_state_fresh.json"),"w"), indent=1)
    json.dump({"rpc_endpoint_label": "Kaia archive RPC (public archive-en.node.kaia.io)", "pin_block": PIN_DOSSIER, "state": pin, "raw_calls": pin_log}, open(os.path.join(base,"raw_state_pin.json"),"w"), indent=1)
    print("fresh block", fresh["block"], "state", {k:fresh["state"][k] for k in ["KRNO_totalSupply","Staking_KRNO_balance","Treasury_excessReserves","Distributor_nextRewardAt_2430","Pair_KLAY_native_balance","Pair_KRNO_balance","Staking_warmupPeriod"]})
    print("pin state", {k:pin["state"][k] for k in ["KRNO_totalSupply","Staking_KRNO_balance","Treasury_excessReserves","Distributor_nextRewardAt_2430","Pair_KLAY_native_balance","Pair_KRNO_balance"]})
    print("fresh quote", fresh["quotes"]["getAmountsIn_3500KRNO_KLAYtoKRNO"])
    print("gasPrice", fresh["gasPrice"], "pin gas", pin["gasPrice"])
    print("codes fresh", {k:v["keccak256"] for k,v in fresh["code"].items()})
    print("equal state pin/fresh:", fresh["state"] == pin["state"], "equal codes:", fresh["code"] == pin["code"])

if __name__ == "__main__":
    main()
