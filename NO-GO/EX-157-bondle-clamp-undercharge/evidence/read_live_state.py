#!/usr/bin/env python3
"""Fresh read-only state pin for Bondle (Shibarium). No signing/broadcasting."""
import json, urllib.request, time, hashlib
from eth_abi import encode, decode
from eth_utils import keccak, to_checksum_address

RPC = "https://rpc.shibarium.shib.io"
PIN = 20462624
MGR = "0xc4d1a89d5BCC5A13c59fe2f3820E20B4f5d3095e"
FORMULA = "0xee30d66bd10c4a7077baaceb18a4cfd552b282e0"
FORMULA_OLD = "0x7d9c7dcf5da5c97eb34542de64681afb9785afd0"
FACTORY = "0xededdbde5ffa62545edf97054edc11013ed72125"
ROUTER = "0x2875f2d86d83635a859029872e745581530ceec7"
WETH = "0xc76f4c819d820369fb2d7c1531ab3bb18e6fe8d8"
V1MGR = "0x97b962ab399bebf439a4a303d9754e79d6925eda"
V2AMGR = "0x9272ddc213739dad3b499c2c1245ff4a2cde313a"

_calls = []
def rpc(method, params):
    payload = {"jsonrpc": "2.0", "id": len(_calls) + 1, "method": method, "params": params}
    req = urllib.request.Request(RPC, data=json.dumps(payload).encode(),
                                 headers={"content-type": "application/json", "user-agent": "Mozilla/5.0"})
    raw = urllib.request.urlopen(req, timeout=60).read().decode()
    _calls.append({"req": payload, "raw": raw})
    d = json.loads(raw)
    if "error" in d:
        return {"error": d["error"]}
    return d["result"]

def sel(sig):
    return keccak(text=sig)[:4].hex()

def call(to, sig, types=(), args=(), block=hex(PIN)):
    data = "0x" + sel(sig) + (encode(types, args).hex() if types else "")
    return rpc("eth_call", [{"to": to, "data": data}, block])

def call_decode(to, sig, out_types, in_types=(), args=(), block=hex(PIN)):
    r = call(to, sig, in_types, args, block)
    if isinstance(r, dict):
        return r
    return decode(out_types, bytes.fromhex(r[2:]))

def main():
    out = {"rpc": RPC, "pinned_block": PIN}
    blk = rpc("eth_getBlockByNumber", [hex(PIN), False])
    out["block"] = blk
    out["block_by_hash"] = rpc("eth_getBlockByHash", [blk["hash"], False])
    out["chain_id"] = rpc("eth_chainId", [])
    out["gas_price"] = rpc("eth_gasPrice", [])
    out["latest_at_read"] = rpc("eth_blockNumber", [])

    out["manager"] = {
        "address": MGR,
        "code": rpc("eth_getCode", [MGR, hex(PIN)]),
        "balance": rpc("eth_getBalance", [MGR, hex(PIN)]),
        "storage": {str(i): rpc("eth_getStorageAt", [MGR, hex(i), hex(PIN)]) for i in range(7)},
        "owner": call_decode(MGR, "owner()", ["address"]),
    }
    out["manager"]["code_hash"] = "0x" + keccak(bytes.fromhex(out["manager"]["code"][2:])).hex()

    out["formula"] = {
        "address": FORMULA,
        "code": rpc("eth_getCode", [FORMULA, hex(PIN)]),
        "slope": call_decode(FORMULA, "slope()", ["uint256"])[0],
        "reserveRatio": call_decode(FORMULA, "reserveRatio()", ["uint32"])[0],
        "old_addr": FORMULA_OLD,
        "old_code": rpc("eth_getCode", [FORMULA_OLD, hex(PIN)]),
        "old_slope": call_decode(FORMULA_OLD, "slope()", ["uint256"])[0],
        "old_reserveRatio": call_decode(FORMULA_OLD, "reserveRatio()", ["uint32"])[0],
    }
    out["formula"]["code_hash"] = "0x" + keccak(bytes.fromhex(out["formula"]["code"][2:])).hex()

    out["siblings"] = {}
    for name, addr in [("v1", V1MGR), ("v2a", V2AMGR)]:
        out["siblings"][name] = {
            "address": addr,
            "code_hash": "0x" + keccak(bytes.fromhex(rpc("eth_getCode", [addr, hex(PIN)])[2:])).hex(),
            "balance": rpc("eth_getBalance", [addr, hex(PIN)]),
            "owner": call_decode(addr, "owner()", ["address"]),
        }

    # tokenList is dynamic array in slot 4 (length read from storage)
    length = int(out["manager"]["storage"]["4"], 16)
    out["tokenList_length"] = length
    tokens = []
    for i in range(length):
        r = call(MGR, "tokenList(uint256)", ["uint256"], [i])
        if isinstance(r, dict):
            tokens.append({"index": i, "error": r})
            continue
        tok = to_checksum_address("0x" + r[-40:])
        info_raw = call(MGR, "tokens(address)", ["address"], [tok])
        w = None
        if not isinstance(info_raw, dict):
            vals = decode(["address", "uint256", "uint256", "bool"], bytes.fromhex(info_raw[2:]))
            w = {"token": vals[0], "tokenbalance": str(vals[1]), "ethBalance": str(vals[2]), "isListed": vals[3]}
        entropy = {
            "index": i, "address": tok,
            "tokens": w,
            "symbol": None, "name": None, "decimals": None,
            "pair": None, "reserves": None,
        }
        try:
            entropy["symbol"] = call_decode(tok, "symbol()", ["string"])[0]
            entropy["name"] = call_decode(tok, "name()", ["string"])[0]
            entropy["decimals"] = call_decode(tok, "decimals()", ["uint8"])[0]
            entropy["totalSupply"] = str(call_decode(tok, "totalSupply()", ["uint256"])[0])
            entropy["TRADING_SUPPLY"] = str(call_decode(tok, "TRADING_SUPPLY()", ["uint256"])[0])
            entropy["LP_SUPPLY"] = str(call_decode(tok, "LP_SUPPLY()", ["uint256"])[0])
        except Exception as e:
            entropy["token_read_error"] = str(e)
        pr = call(FACTORY, "getPair(address,address)", ["address", "address"], [tok, WETH])
        if not isinstance(pr, dict):
            pair = to_checksum_address("0x" + pr[-40:])
            entropy["pair"] = pair
            if int(pair, 16) != 0:
                entropy["reserves"] = {
                    "getReserves": [str(x) for x in call_decode(pair, "getReserves()", ["uint112", "uint112", "uint32"])],
                    "token0": call_decode(pair, "token0()", ["address"])[0],
                    "token1": call_decode(pair, "token1()", ["address"])[0],
                }
        tokens.append(entropy)
    out["tokens"] = tokens

    # recent manager logs from dossier pin to fresh pin
    logs = rpc("eth_getLogs", [{"address": MGR, "fromBlock": hex(20448080), "toBlock": hex(PIN)}])
    out["manager_logs_since_dossier_pin"] = logs
    # also token creation factory/manager recent logs? tokenList length 26 matches dossier; capture any TokenCreated from manager logs anyway.

    with open("execution-campaign/reports/EX-157-bondle-clamp-undercharge/evidence/live_state.json", "w") as f:
        json.dump(out, f, indent=1)
    with open("execution-campaign/reports/EX-157-bondle-clamp-undercharge/evidence/raw_rpc_calls.json", "w") as f:
        json.dump(_calls, f, indent=1)
    # compact stdout summary
    active = []
    for t in tokens:
        info = t.get("tokens")
        if info and not info["isListed"] and int(info["tokenbalance"]) > 0:
            active.append((t["index"], t["address"], t["symbol"], int(info["ethBalance"]),
                           int(info["tokenbalance"]), t["pair"]))
    print("pin", PIN, "hash", blk["hash"], "ts", blk["timestamp"], "gasPrice", int(out["gas_price"], 16))
    print("tokenList_length", length, "active_unlisted", len(active))
    print("formula", FORMULA, "slope", out["formula"]["slope"], "rr", out["formula"]["reserveRatio"])
    print("manager code_hash", out["manager"]["code_hash"], "size", (len(out["manager"]["code"]) - 2)//2)
    print("formula code_hash", out["formula"]["code_hash"], "size", (len(out["formula"]["code"]) - 2)//2)
    print("logs since dossier pin", "error" if isinstance(logs, dict) else len(logs))
    for x in active:
        print(x)

if __name__ == "__main__":
    main()
