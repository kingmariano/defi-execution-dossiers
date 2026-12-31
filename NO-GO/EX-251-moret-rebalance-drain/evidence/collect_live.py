#!/usr/bin/env python3
"""Read-only fresh-state collector for EX-251 Moret (Polygon, chain 137).
No keys, no signing, no transactions. Saves raw RPC reads to live_state_pinned.json.
"""
import json, os, hashlib, urllib.request, datetime
from Crypto.Hash import keccak

RPC = os.environ.get("POLYGON_RPC_URL", "https://polygon.gateway.tenderly.co")
PIN = int(os.environ.get("PIN_BLOCK", "99926232"))
OUT = os.path.join(os.path.dirname(__file__), "live_state_pinned.json")
USDC = "0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174"
VAULT = "0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59"
ORACLE = "0x890428f554D69e9a3693a957c576205F35A1553B"
MATHLIB = "0xb935ADd053e6239B11CB3EdE728419a9E7233893"
TOKENS = [
    "0xD60f09581A1438C1E20Bd8CA208eC800A9BC50f7", "0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59",
    "0x3E9143070fAD24F694EbD6b2243b7fAE58be3e41", "0x203AE59E02769F591F2C11F114Ad038A3f842324",
    "0x5ec0A85f13ee1E4ee3bd3aaeDca69B1Be82A0bfb", "0x33ae9fb21dc9e3fd47da33c1f7aaa15cb8e73d62",
    "0xE203aC0Dec8cF45974778A7ceA90d993C3afC449", "0x00c804D7d7672Fee2DEFE603894E3e1c19D39911",
    "0xd327Aee5cb3CD9B8D1e214ceaa02bd51021A7586", "0xC4c871555C013e56405F88E70c1Ca2774a2ce689",
    "0x008eF9aa624F2B31fF90ED311A0349Bf71273ceD", "0x716dD4e7E2848c53C6f379A5285dDF0172BbF4a7",
    "0x3cb40E9e6d0adbE5699EEEa50f970095406BdC36", "0x56e89176110422d002A39f00aB08FECC3B645271",
    "0x5241ECBbA82c5154fF39F5BfAd267294B509c7a1", "0x8A8095633DA7273802Ef13B83fEEd2f9b7b3038A",
    "0x83A2D220132B7f7C07BC4Bd859CA753B04df48aC",
]

def call(method, params):
    import time
    last = None
    for attempt in range(8):
        try:
            req = urllib.request.Request(RPC, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),
                                        headers={"content-type":"application/json"})
            with urllib.request.urlopen(req, timeout=60) as r:
                out = json.load(r)
            if "error" in out:
                raise RuntimeError(f"{method}: {out['error']}")
            return out["result"]
        except Exception as e:
            last = e
            time.sleep(0.7 * (attempt + 1))
    raise last

def raw_call(method, params):
    import time
    last = None
    for attempt in range(8):
        try:
            req = urllib.request.Request(RPC, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),
                                        headers={"content-type":"application/json"})
            with urllib.request.urlopen(req, timeout=60) as r:
                return json.load(r)
        except Exception as e:
            last = e
            time.sleep(0.7 * (attempt + 1))
    raise last

def hexint(x): return int(x, 16)

def codehash(addr, block):
    code = call("eth_getCode", [addr, block])
    b = bytes.fromhex(code[2:])
    k = keccak.new(digest_bits=256); k.update(b)
    return {"address": addr, "bytes": len(b), "sha256": "0x"+hashlib.sha256(b).hexdigest(), "keccak256": "0x"+k.hexdigest(), "code": code}

def erc20_balance(token, addr, block):
    data = "0x70a08231" + addr[2:].lower().rjust(64, "0")
    return hexint(call("eth_call", [{"to": token, "data": data}, block]))

def erc20_supply(token, block):
    return hexint(call("eth_call", [{"to": token, "data": "0x18160ddd"}, block]))

def main():
    bn_hex = call("eth_blockNumber", [])
    latest = hexint(bn_hex)
    pin_hex = hex(PIN)
    block = call("eth_getBlockByNumber", [pin_hex, False])
    header = {k: block.get(k) for k in ["number","hash","parentHash","timestamp","gasLimit","gasUsed","baseFeePerGas","miner","difficulty"]}
    header["number_int"] = hexint(header["number"])
    header["timestamp_int"] = hexint(header["timestamp"])
    header["timestamp_utc"] = datetime.datetime.fromtimestamp(header["timestamp_int"], datetime.timezone.utc).isoformat().replace("+00:00","Z")
    header["baseFeePerGas_wei"] = hexint(header.get("baseFeePerGas","0x0"))
    out = {
        "collected_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat().replace("+00:00","Z"),
        "rpc": RPC + " (public read-only; env name POLYGON_RPC_URL)",
        "chain_id": hexint(call("eth_chainId", [])),
        "pinned_block": PIN,
        "rpc_latest_block_at_collect": latest,
        "header": header,
        "gas_price_rpc_wei": hexint(call("eth_gasPrice", [])),
        "vault": {
            "address": VAULT,
            "usdc_balance_raw": erc20_balance(USDC, VAULT, pin_hex),
            "lp_total_supply_raw": erc20_supply(VAULT, pin_hex),
            "code": codehash(VAULT, pin_hex),
        },
        "usdc": {
            "address": USDC,
            "decimals": hexint(call("eth_call", [{"to": USDC, "data": "0x313ce567"}, pin_hex])),
            "symbol_hex": call("eth_call", [{"to": USDC, "data": "0x95d89b41"}, pin_hex]),
            "code": codehash(USDC, pin_hex),
        },
        "oracle": codehash(ORACLE, pin_hex),
        "mathlib": codehash(MATHLIB, pin_hex),
        "deployer": {
            "address": "0x015b5fd572de0a7c1478075e1710a0505184520d",
            "nonce": hexint(call("eth_getTransactionCount", ["0x015b5fd572de0a7c1478075e1710a0505184520d", "latest"])),
            "code": call("eth_getCode", ["0x015b5fd572de0a7c1478075e1710a0505184520d", "latest"]),
        },
        "all_value_holders": [],
    }
    for t in TOKENS:
        out["all_value_holders"].append({
            "address": t,
            "usdc_balance_raw": erc20_balance(USDC, t, pin_hex),
            "lp_total_supply_raw": erc20_supply(t, pin_hex),
        })
    # raw eth_call of rebalance selector at pin to show view-sim succeeds / returns empty
    out["raw_rebalance_eth_call_at_pin"] = raw_call("eth_call", [{"from":"0x000000000000000000000000000000000000bEEF","to":VAULT,"data":"0x7d7c2a1c"}, pin_hex])
    json.dump(out, open(OUT, "w"), indent=1)
    print("wrote", OUT, "pin", PIN, "vault_usdc", out["vault"]["usdc_balance_raw"], "supply", out["vault"]["lp_total_supply_raw"])

if __name__ == "__main__":
    main()
