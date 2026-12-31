#!/usr/bin/env python3
"""Fresh Harmony One live-state read for EX-431 (WagmiDAO redeem ratio).
Usage: RPC_URL_HARMONY=https://api.harmony.one python3 live_checks.py > fresh_state.json
Read-only JSON-RPC; no keys in URL; no signing/broadcast."""
import os, json, time, hashlib, urllib.request
from eth_abi import encode, decode
from eth_utils import keccak, to_checksum_address

URL = os.environ.get("RPC_URL_HARMONY", "https://api.harmony.one")

def rpc(url, method, params=None):
    payload = {"jsonrpc": "2.0", "id": 1, "method": method, "params": params or []}
    req = urllib.request.Request(url, data=json.dumps(payload).encode(),
                                 headers={"content-type": "application/json", "user-agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        out = json.loads(r.read())
    if "error" in out:
        raise RuntimeError(f"{method}: {out['error']}")
    return out["result"]

def sel(sig):
    return "0x" + keccak(text=sig)[:4].hex()

def call(to, sig, args=(), types=None, block="latest"):
    data = sel(sig)
    if args:
        in_types = []
        for a in args:
            if isinstance(a, str) and a.startswith("0x") and len(a) == 42: in_types.append("address")
            elif isinstance(a, int): in_types.append("uint256")
            else: in_types.append("bytes")
        data += encode(in_types, args).hex()
    raw = rpc(URL, "eth_call", [{"to": to, "data": data}, hex(block) if isinstance(block, int) else block])
    val = None
    if types:
        val = list(decode(types, bytes.fromhex(raw[2:])))
    return {"call": f"{to}.{sig}", "args": [str(x) for x in args], "raw": raw, "decoded": val}

# Harmony One addresses from dossier / live deployment discovery
ADDRS = {
  "redeem_target": "0x0D4db79a2927de0bc1C7236aeEd9096c54306c3a",
  "redeem_sibling_A": "0x5cE6B9bc3754568946D59C18039412b73b80ab94",
  "redeem_sibling_B": "0x37a26727b7eA4AC859cb65bd1a322eBa814c5e7E",
  "gmi": "0x8750F5651AF49950b5419928Fecefca7c82141E3",
  "usdc_1usdc": "0x985458E523dB3d53125813eD68c274899e9DfAb4",
  "pair_gmi_usdc": "0x73919726cC9d988cEa1a378772e5f775dF33C049",
  "pair_usdc_wone": "0x14e505d9961Ee91AbC151da22D4DAcB1366e0EC1",
  "wone": "0xcF664087a5bB0237a0BAd6742852ec6c8d69A27a",
  "pair_gmi_wone": "0x82010f032dc952af5feb4e58ac8bfe1684876af5",
  "factory": "0xfe33b03a49a1fcd095a8434dd625c2d2735e84b8",
}

def main():
    latest = int(rpc(URL, "eth_blockNumber"), 16)
    block = rpc(URL, "eth_getBlockByNumber", [hex(latest), False])
    ts = int(block["timestamp"], 16)
    out = {
        "rpc_env": "RPC_URL_HARMONY" if os.environ.get("RPC_URL_HARMONY") else "default_public https://api.harmony.one",
        "chain_id": int(rpc(URL, "eth_chainId"), 16),
        "latest_block": latest,
        "latest_block_hash": block["hash"],
        "latest_block_timestamp": ts,
        "latest_block_timestamp_iso": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(ts)),
        "now_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "eth_gasPrice": int(rpc(URL, "eth_gasPrice"), 16),
        "code": {},
        "calls": {},
        "block_header_raw": block,
    }
    for name, a in ADDRS.items():
        code = rpc(URL, "eth_getCode", [to_checksum_address(a), hex(latest)])
        out["code"][name] = {
            "address": to_checksum_address(a),
            "size_bytes": (len(code) - 2) // 2,
            "sha256": hashlib.sha256(bytes.fromhex(code[2:])).hexdigest(),
            "raw_code_prefix": code[:100],
        }
    c = out["calls"]
    red = ADDRS["redeem_target"]
    c["redeem_usdc"] = call(red, "usdc()", (), ["address"])
    c["redeem_wagmi"] = call(red, "wagmi()", (), ["address"])
    c["redeem_ratio"] = call(red, "ratio()", (), ["uint256"])
    c["redeem_owner"] = call(red, "owner()", (), ["address"])
    c["redeem_usdc_balance"] = call(ADDRS["usdc_1usdc"], "balanceOf(address)", (red,), ["uint256"])
    c["redeem_gmi_balance"] = call(ADDRS["gmi"], "balanceOf(address)", (red,), ["uint256"])
    c["redeem_A_usdc_balance"] = call(ADDRS["usdc_1usdc"], "balanceOf(address)", (ADDRS["redeem_sibling_A"],), ["uint256"])
    c["redeem_A_gmi_balance"] = call(ADDRS["gmi"], "balanceOf(address)", (ADDRS["redeem_sibling_A"],), ["uint256"])
    c["redeem_B_usdc_balance"] = call(ADDRS["usdc_1usdc"], "balanceOf(address)", (ADDRS["redeem_sibling_B"],), ["uint256"])
    c["redeem_B_gmi_balance"] = call(ADDRS["gmi"], "balanceOf(address)", (ADDRS["redeem_sibling_B"],), ["uint256"])
    c["pair_gmi_usdc_token0"] = call(ADDRS["pair_gmi_usdc"], "token0()", (), ["address"])
    c["pair_gmi_usdc_token1"] = call(ADDRS["pair_gmi_usdc"], "token1()", (), ["address"])
    c["pair_gmi_usdc_reserves"] = call(ADDRS["pair_gmi_usdc"], "getReserves()", (), ["uint112", "uint112", "uint32"])
    c["pair_usdc_wone_token0"] = call(ADDRS["pair_usdc_wone"], "token0()", (), ["address"])
    c["pair_usdc_wone_token1"] = call(ADDRS["pair_usdc_wone"], "token1()", (), ["address"])
    c["pair_usdc_wone_reserves"] = call(ADDRS["pair_usdc_wone"], "getReserves()", (), ["uint112", "uint112", "uint32"])
    c["pair_gmi_wone_token0"] = call(ADDRS["pair_gmi_wone"], "token0()", (), ["address"])
    c["pair_gmi_wone_token1"] = call(ADDRS["pair_gmi_wone"], "token1()", (), ["address"])
    c["pair_gmi_wone_reserves"] = call(ADDRS["pair_gmi_wone"], "getReserves()", (), ["uint112", "uint112", "uint32"])
    c["gmi_total_supply"] = call(ADDRS["gmi"], "totalSupply()", (), ["uint256"])
    c["usdc_total_supply"] = call(ADDRS["usdc_1usdc"], "totalSupply()", (), ["uint256"])
    c["wone_total_supply"] = call(ADDRS["wone"], "totalSupply()", (), ["uint256"])
    c["factory_allPairsLength"] = call(ADDRS["factory"], "allPairsLength()", (), ["uint256"])
    # Test whether a new eth_call/state at higher block exists is already captured by latest_block == 93624315.
    # raw eth_getLogs / pending tx not needed; chain halts at latest.
    print(json.dumps(out, indent=1))

if __name__ == "__main__":
    main()
