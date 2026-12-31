#!/usr/bin/env python3
"""Fresh read-only live-state checks for EX-435 (xApp / CrossFi).

All reads are public, keyless endpoints. No transaction is signed or broadcast.
Run from anywhere: python3 live_checks.py <out_dir>
"""
import base64
import datetime
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import bech32
from Crypto.Hash import keccak

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
os.makedirs(OUT, exist_ok=True)

HEIGHT = 10748935
TM_RPC = "https://rpc.crossfi.nodestake.org"
LCD = "https://api.crossfi.nodestake.org"
EVM_RPCS = [
    "https://rpc.mainnet.ms/",
    "https://crossfi-rpc.publicnode.com",
    "https://evm.crossfi.org",
    "https://rpc.crossfi.org",
]
ADDR = {
    "staking_lpusd": "0xBA9826C84304118bd444EFC6980753aA8083b4A4",
    "staking_v1": "0x96500a433E0b67B3438cf01677E38c9EFDeF4a56",
    "staking_v2": "0x85ad90c682c732648335367fd49bfaaf4dfd77d4",
    "pair_lpusd": "0xae5BcC1Ef83CC3d3a8f69E9eB5380458eDbC1788",
    "pair_lpxfi": "0x90b71b077BD5b7Ae47a19153Cd8E7BB5b8077E80",
    "factory": "0x3ca837175312070f4E4fF64972a199122Ee03805",
    "token0": "0x8BD5Fe9286B039cc38d9B63865a8E87736382CCF",
    "wxfi": "0xC537D12bd626B135B251cCa43283EFF69eC109c4",
    "usdc": "0x7bBcE15166bBc008EC1aDF9b3D6bbA0602FCE7Ba",
    "weth": "0xa084d905e3f35C6b86B5e672C2e72B0472ddA1e3",
    "owner": "0x840ac87F01256245bCD56be53a49445bc4b64eaA",
    "fresh_sample_1": "0x000000000000000000000000000000000000dEaD",
    "fresh_sample_2": "0xB0B0000000000000000000000000000000000b0b",
}
PAIR_CODE_HASH = "0x94422cba21f733fd0e3124681f07a9d20638fcda0caa817cb7b32e73e3f6712e"


def get_json(url, timeout=30):
    last = None
    for attempt in range(5):
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        try:
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return json.loads(r.read().decode())
        except Exception as e:
            last = e
            time.sleep(1 + attempt)
    raise last


def get_text(url, timeout=30):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return {"ok": True, "status": r.status, "url": r.geturl(), "body": r.read().decode(errors="replace")[:2000]}
    except urllib.error.HTTPError as e:
        return {"ok": False, "status": e.code, "url": url, "error": str(e)}
    except Exception as e:
        return {"ok": False, "status": None, "url": url, "error": str(e)}


def to_bech32(addr):
    return bech32.bech32_encode("mx", bech32.convertbits(bytes.fromhex(addr.lower().replace("0x", "")), 8, 5))


def keccak_hex(data_bytes):
    k = keccak.new(digest_bits=256)
    k.update(data_bytes)
    return "0x" + k.hexdigest()


def abci_query(keyhex, height=HEIGHT):
    data = urllib.parse.quote("0x" + keyhex, safe="")
    path = urllib.parse.quote('"/store/evm/key"')
    url = f"{TM_RPC}/abci_query?path={path}&data={data}&height={height}&prove=false"
    d = get_json(url)
    return d["result"]["response"]


def code_by_hash(code_hash):
    resp = abci_query("01" + code_hash.lower().replace("0x", ""))
    if resp.get("code", 0) != 0:
        raise RuntimeError(f"ABCI error {resp.get('code')}: {resp.get('log')}")
    return base64.b64decode(resp.get("value") or "")


def storage_raw(addr, slot_hex_or_int):
    a = addr.lower().replace("0x", "")
    if isinstance(slot_hex_or_int, int):
        s = hex(slot_hex_or_int)[2:]
    else:
        s = slot_hex_or_int.lower().replace("0x", "")
    s = s.rjust(64, "0")
    resp = abci_query("02" + a + s)
    if resp.get("code", 0) != 0:
        raise RuntimeError(f"ABCI error {resp.get('code')}: {resp.get('log')}")
    raw = base64.b64decode(resp.get("value") or "")
    if not raw:
        return "0x" + "0" * 64
    return "0x" + raw.rjust(32, b"\0")[-32:].hex()


def storage_uint(addr, slot):
    return int(storage_raw(addr, slot), 16)


def mapping_slot(addr_key, slot_num):
    inner = bytes.fromhex(addr_key.lower().replace("0x", "").rjust(64, "0")) + slot_num.to_bytes(32, "big")
    return keccak_hex(inner)


def mapping_addr_slot(addr, mapping_slot_num, key_addr):
    return int(storage_raw(addr, mapping_slot(key_addr, mapping_slot_num)), 16)


def main():
    started = datetime.datetime.now(datetime.timezone.utc).isoformat()
    status = get_json(f"{TM_RPC}/status")
    latest_block = get_json(f"{LCD}/cosmos/base/tendermint/v1beta1/blocks/latest")
    pinned_block = get_json(f"{LCD}/cosmos/base/tendermint/v1beta1/blocks/{HEIGHT}")
    with open(os.path.join(OUT, "raw_chain_status.json"), "w") as f:
        json.dump({"fetched_at": started, "tendermint_status": status, "latest_block": latest_block, "pinned_block": pinned_block}, f, indent=1)

    # EVM RPC probes
    probes = []
    for rpc in EVM_RPCS:
        body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "eth_chainId", "params": []}).encode()
        entry = {"rpc": rpc}
        try:
            req = urllib.request.Request(rpc, data=body, headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=15) as r:
                entry.update({"ok": True, "http_status": r.status, "body": r.read().decode(errors="replace")[:500]})
        except urllib.error.HTTPError as e:
            entry.update({"ok": False, "http_status": e.code, "body": e.read().decode(errors="replace")[:300]})
        except Exception as e:
            entry.update({"ok": False, "error": str(e)})
        probes.append(entry)
    web_probes = {
        "xfiscan.com": get_text("https://xfiscan.com/"),
        "rpc.mainnet.ms": get_text("https://rpc.mainnet.ms/"),
        "get.crossfi.org": get_text("https://get.crossfi.org/"),
        "bridge.crossfi.org": get_text("https://bridge.crossfi.org/"),
        "xfibridge.crossfi.org": get_text("https://xfibridge.crossfi.org/evm-to-cosmos"),
    }
    with open(os.path.join(OUT, "raw_evm_rpc_probes.json"), "w") as f:
        json.dump({"evm_rpc": probes, "web": {k: {kk: vv for kk, vv in v.items() if kk != "body"} for k, v in web_probes.items()}}, f, indent=1)

    # LCD accounts + balances
    accounts = {}
    for name, addr in ADDR.items():
        b = to_bech32(addr)
        rec = {"address_hex": addr, "bech32": b}
        try:
            rec["account"] = get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{b}")
        except Exception as e:
            rec["account_error"] = str(e)
        try:
            rec["balances"] = get_json(f"{LCD}/cosmos/bank/v1beta1/balances/{b}")
        except Exception as e:
            rec["balances_error"] = str(e)
        accounts[name] = rec
    with open(os.path.join(OUT, "raw_lcd_accounts.json"), "w") as f:
        json.dump(accounts, f, indent=1)

    # Code runtime fetch + code hash verification
    code_info = {}
    for name in ["staking_lpusd", "staking_v1", "staking_v2", "pair_lpusd", "pair_lpxfi", "token0", "wxfi", "usdc", "weth"]:
        rec = accounts[name]
        ch = rec.get("account", {}).get("account", {}).get("code_hash")
        if not ch:
            code_info[name] = {"code_hash": None, "error": "no code_hash in LCD"}
            continue
        runtime = code_by_hash(ch)
        computed = keccak_hex(runtime)
        fn = os.path.join(OUT, f"runtime_{name}.hex")
        with open(fn, "w") as f:
            f.write("0x" + runtime.hex())
        code_info[name] = {
            "address": ADDR[name],
            "account_code_hash": ch,
            "runtime_len_bytes": len(runtime),
            "computed_keccak256": computed,
            "code_hash_matches": computed.lower() == ch.lower(),
            "runtime_file": os.path.basename(fn),
        }
    with open(os.path.join(OUT, "code_hashes_fresh.json"), "w") as f:
        json.dump({"abi_note": "runtime fetched via ABCI /abci_query path=/store/evm/key data=0x01||code_hash", "contracts": code_info}, f, indent=1)

    # Target storage slots
    target = ADDR["staking_lpusd"]
    target_slots = {}
    for s in range(0, 15):
        raw = storage_raw(target, s)
        target_slots[str(s)] = {"raw": raw, "uint": int(raw, 16)}
    target_slots["userRewardPerTokenPaid_fresh1"] = {
        "key": mapping_slot(ADDR["fresh_sample_1"], 13),
        "uint": mapping_addr_slot(target, 13, ADDR["fresh_sample_1"]),
    }
    target_slots["userRewardPerTokenPaid_fresh2"] = {
        "key": mapping_slot(ADDR["fresh_sample_2"], 13),
        "uint": mapping_addr_slot(target, 13, ADDR["fresh_sample_2"]),
    }
    target_slots["rewards_fresh1"] = {
        "key": mapping_slot(ADDR["fresh_sample_1"], 14),
        "uint": mapping_addr_slot(target, 14, ADDR["fresh_sample_1"]),
    }
    target_slots["totalSupply_receipt_pair_balance_slot"] = {
        "pair_balanceOf_target": mapping_addr_slot(ADDR["pair_lpusd"], 1, target)
    }
    with open(os.path.join(OUT, "raw_abci_target_lpusd.json"), "w") as f:
        json.dump({"height": HEIGHT, "address": target, "slots": target_slots}, f, indent=1)

    # Pair lpUSD state
    pair_slots = {}
    for s in [0, 5, 6, 7, 8, 11, 12]:
        raw = storage_raw(ADDR["pair_lpusd"], s)
        pair_slots[str(s)] = {"raw": raw, "uint": int(raw, 16)}
    pair_slots["balanceOf_target"] = mapping_addr_slot(ADDR["pair_lpusd"], 1, target)
    pair_slots["balanceOf_fresh1"] = mapping_addr_slot(ADDR["pair_lpusd"], 1, ADDR["fresh_sample_1"])
    with open(os.path.join(OUT, "raw_abci_pair_lpusd.json"), "w") as f:
        json.dump({"height": HEIGHT, "address": ADDR["pair_lpusd"], "slots": pair_slots}, f, indent=1)

    # pair lpXFI state
    pair_xfi_slots = {"0": {"raw": storage_raw(ADDR["pair_lpxfi"], 0), "uint": storage_uint(ADDR["pair_lpxfi"], 0)}}
    for s in [5, 6, 7, 8]:
        raw = storage_raw(ADDR["pair_lpxfi"], s)
        pair_xfi_slots[str(s)] = {"raw": raw, "uint": int(raw, 16)}
    with open(os.path.join(OUT, "raw_abci_pair_lpxfi.json"), "w") as f:
        json.dump({"height": HEIGHT, "address": ADDR["pair_lpxfi"], "slots": pair_xfi_slots}, f, indent=1)

    # Factory + all 14 pairs (array slot 3)
    fac = ADDR["factory"]
    allpairs_len = storage_uint(fac, 3)
    base = int(keccak_hex(bytes(31) + b"\x03"), 16)
    pairs = []
    for i in range(allpairs_len):
        p_raw = storage_uint(fac, base + i)
        p_addr = "0x" + p_raw.to_bytes(32, "big")[-20:].hex()
        s0 = storage_uint(p_addr, 0)
        s5 = storage_uint(p_addr, 5)
        s6 = storage_uint(p_addr, 6)
        s7 = storage_uint(p_addr, 7)
        s8 = storage_uint(p_addr, 8)
        r0 = s8 & ((1 << 112) - 1)
        r1 = (s8 >> 112) & ((1 << 112) - 1)
        ts = s8 >> 224
        t0 = "0x" + s6.to_bytes(32, "big")[-20:].hex()
        t1 = "0x" + s7.to_bytes(32, "big")[-20:].hex()
        ch_pair = None
        try:
            b = to_bech32(p_addr)
            ch_pair = get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{b}")["account"].get("code_hash")
        except Exception:
            pass
        pairs.append({
            "index": i, "pair": p_addr, "totalSupply": s0,
            "token0": t0, "token1": t1, "reserve0": r0, "reserve1": r1,
            "blockTimestampLast": ts, "factory": "0x" + s5.to_bytes(32, "big")[-20:].hex(),
            "code_hash": ch_pair,
        })
    with open(os.path.join(OUT, "raw_abci_factory_pairs.json"), "w") as f:
        json.dump({"height": HEIGHT, "factory": fac, "factory_code_hash": accounts["factory"]["account"]["account"].get("code_hash"), "allPairs_len": allpairs_len, "pairs": pairs}, f, indent=1)

    # Decode state snapshot + economics/precision math
    tslots = {int(k): v["uint"] for k, v in target_slots.items() if k.isdigit()}
    pts = pair_slots["8"]["uint"]
    p_r0 = pts & ((1 << 112) - 1)
    p_r1 = (pts >> 112) & ((1 << 112) - 1)
    p_ts = pts >> 224
    xs = pair_xfi_slots["8"]["uint"]
    x_r0 = xs & ((1 << 112) - 1)
    x_r1 = (xs >> 112) & ((1 << 112) - 1)
    x_ts = xs >> 224
    native_balance = int(accounts["staking_lpusd"]["balances"]["balances"][0]["amount"])
    rpt = tslots[12]
    period_finish = tslots[8]
    last_update = tslots[11]
    pinned_time = int(datetime.datetime.fromisoformat(latest_block["block"]["header"]["time"].replace("Z", "+00:00")).timestamp())
    # T = floor(balance*1e18/RPT) exact in Python ints
    T = (native_balance * 10**18) // rpt
    earned = (T * rpt) // 10**18
    residual = native_balance - earned
    pair_total = pair_slots["0"]["uint"]
    share = T / pair_total
    lp_need_usdc = p_r0 * T // pair_total
    lp_need_token0 = p_r1 * T // pair_total
    # if pair reserves are scaled by totalSupply (UniswapV2): amounts proportional
    snapshot = {
        "height": HEIGHT,
        "block_time": latest_block["block"]["header"]["time"],
        "block_hash_base64": pinned_block["block_id"]["hash"],
        "chain_id": latest_block["block"]["header"]["chain_id"],
        "target": {
            "address": target,
            "code_hash_LCD": accounts["staking_lpusd"]["account"]["account"].get("code_hash"),
            "code_hash_computed": code_info["staking_lpusd"]["computed_keccak256"],
            "runtime_len": code_info["staking_lpusd"]["runtime_len_bytes"],
            "native_xfi_wei": native_balance,
            "slot2_totalSupply": tslots[2],
            "slot5_owner": "0x" + tslots[5].to_bytes(32, "big")[-20:].hex(),
            "slot6_reentrancy_status": tslots[6],
            "slot7_paused": tslots.get(7, 0),
            "slot8_periodFinish": period_finish,
            "slot9_rewardRate": tslots[9],
            "slot10_rewardsDuration": tslots[10],
            "slot11_lastUpdateTime": last_update,
            "slot12_rewardPerTokenStored": rpt,
            "rewardPerToken_live_computed": rpt,  # min(now, periodFinish)==lastUpdateTime => dt 0
            "userRewardPerTokenPaid_fresh": target_slots["userRewardPerTokenPaid_fresh1"]["uint"],
            "rewards_fresh": target_slots["rewards_fresh1"]["uint"],
            "receipt_totalSupply_equals_pair_balance": tslots[2] == pair_slots["balanceOf_target"],
            "max_T_lp_units": T,
            "max_earned_wei": earned,
            "residual_wei": residual,
            "max_earned_xfi": earned / 1e18,
        },
        "pair_lpusd": {
            "address": ADDR["pair_lpusd"],
            "totalSupply": pair_total,
            "reserve0_raw": p_r0, "reserve0_decimals": 6, "reserve0_usdc": p_r0 / 1e6,
            "reserve1_raw": p_r1, "reserve1_decimals": 18, "reserve1_token0": p_r1 / 1e18,
            "blockTimestampLast": p_ts,
            "token0": "0x" + pair_slots["6"]["uint"].to_bytes(32, "big")[-20:].hex(),
            "token1": "0x" + pair_slots["7"]["uint"].to_bytes(32, "big")[-20:].hex(),
            "factory": "0x" + pair_slots["5"]["uint"].to_bytes(32, "big")[-20:].hex(),
            "staking_pair_balance": pair_slots["balanceOf_target"],
            "share_pct": share * 100,
            "lp_need_usdc_raw": lp_need_usdc,
            "lp_need_usdc": lp_need_usdc / 1e6,
            "lp_need_token0_raw": lp_need_token0,
            "lp_need_token0": lp_need_token0 / 1e18,
        },
        "pair_lpxfi": {
            "address": ADDR["pair_lpxfi"],
            "totalSupply": pair_xfi_slots["0"]["uint"],
            "reserve0_raw": x_r0, "reserve1_raw": x_r1, "blockTimestampLast": x_ts,
            "token0": "0x" + pair_xfi_slots["6"]["uint"].to_bytes(32, "big")[-20:].hex(),
            "token1": "0x" + pair_xfi_slots["7"]["uint"].to_bytes(32, "big")[-20:].hex(),
        },
        "balances_other": {k: accounts[k].get("balances") for k in ["staking_v1", "staking_v2", "wxfi"]},
        "pinned_time_unix": pinned_time,
        "period_finish_past": period_finish < pinned_time,
        "dt_since_period_finish": pinned_time - period_finish,
        "today_utc": started,
        "height_stalled_age_days": (datetime.datetime.now(datetime.timezone.utc) - datetime.datetime.fromisoformat(latest_block["block"]["header"]["time"].replace("Z", "+00:00"))).total_seconds() / 86400,
    }
    with open(os.path.join(OUT, "state_snapshot_fresh.json"), "w") as f:
        json.dump(snapshot, f, indent=1)

    # Pricing
    llama_url = (
        "https://coins.llama.fi/prices/current/"
        "crossfi:0xC537D12bd626B135B251cCa43283EFF69eC109c4,"
        "crossfi:0x7bBcE15166bBc008EC1aDF9b3D6bbA0602FCE7Ba,"
        "crossfi:0xa084d905e3f35C6b86B5e672C2e72B0472ddA1e3,"
        "coingecko:crossfi-2,coingecko:ethereum"
    )
    prices = {
        "fetched_at": started,
        "defillama_coins": get_json(llama_url),
        "coingecko_simple": get_json("https://api.coingecko.com/api/v3/simple/price?ids=crossfi-2,crossfi&vs_currencies=usd&include_last_updated_at=true"),
        "coingecko_crossfi2": get_json("https://api.coingecko.com/api/v3/coins/crossfi-2?localization=false&tickers=false&market_data=true&community_data=false&developer_data=false"),
    }
    with open(os.path.join(OUT, "prices_fresh.json"), "w") as f:
        json.dump(prices, f, indent=1)

    meta = {
        "started_at": started,
        "finished_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "height_arg": HEIGHT,
        "latest_height_observed": int(status["result"]["sync_info"]["latest_block_height"]),
        "latest_block_time": status["result"]["sync_info"]["latest_block_time"],
        "stagnant": int(status["result"]["sync_info"]["latest_block_height"]) == HEIGHT,
        "endpoints": {"tendermint": TM_RPC, "lcd": LCD, "evm_rpcs_probed": EVM_RPCS},
    }
    with open(os.path.join(OUT, "live_checks_meta.json"), "w") as f:
        json.dump(meta, f, indent=1)
    print(json.dumps(meta, indent=1))


if __name__ == "__main__":
    main()
