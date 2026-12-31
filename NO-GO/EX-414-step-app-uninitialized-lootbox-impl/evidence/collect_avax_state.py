#!/usr/bin/env python3
"""Read-only fresh Avalanche C-Chain state collector for EX-414 (Step App).
Uses JSON-RPC batches at one pinned block for speed/consistency."""
import json, subprocess, time, urllib.request
from pathlib import Path

RPC = "https://avalanche-c-chain-rpc.publicnode.com"
OUT = Path(__file__).resolve().parent
IMPL = "0x3760aDa83600ee9D3A59F92F0362EBD9116e3236"
OLD_IMPL = "0xfBd1128389a49FED21d49D8c21d2c8c25E8044bd"
PROXY = "0x2Df7ac4F161c948960A1eECCc6aB51562200b2bf"
PROXYADMIN = "0x68b2dFC494362AAE300F2C401019205d8960226b"
FITFI = "0x714f020C54cc9D104B6F4f6998C63ce2a31D1888"
STAKING = "0x66f163d0b18b7A1A6a710eeB80738b389b2D26d5"
PANGA_PAIR = "0x1bB665942381FB2E67c4dCCb04E6CfE7f130E93C"
PANGA_ROUTER = "0xE54Ca86531e17Ef3616d22Ca28b0D458b6C89106"
WAVAX = "0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7"
TOKENS = {
    "FITFI": ("0x714f020C54cc9D104B6F4f6998C63ce2a31D1888", 18),
    "USDC": ("0xB97EF9Ef8734C71904D8002F8b6Bc66Dd9c48a6E", 6),
    "USDT": ("0x9702230A8Ea53601f5cD2dc00fDBc13d4dF4A8c7", 6),
    "WAVAX": ("0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7", 18),
    "USDC.e": ("0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664", 6),
    "USDT.e": ("0xc7198437980c041c805A1EDcbA50c1Ce5db95118", 6),
    "WETH.e": ("0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB", 18),
    "DAI.e": ("0xd586E7F844cEa2F87f50152665BCbc2C279D8d70", 18),
    "JOE": ("0x6e84a6216eA6dACC71eE8E6b0a5B7322EEbC0fDd", 18),
    "PNG": ("0x60781C2586D68229fde47564546784ab3fACA982", 18),
    "sAVAX": ("0x2b2C81e08f1Af8835a78Bb2A90AE924ACE0eA4bE", 18),
}


def post(payload):
    req = urllib.request.Request(RPC, data=json.dumps(payload).encode(), headers={"content-type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


def single(method, params, retry=5):
    for i in range(retry):
        try:
            d = post({"jsonrpc": "2.0", "id": 1, "method": method, "params": params})
            if "error" in d:
                raise RuntimeError(str(d["error"]))
            return d["result"]
        except Exception:
            if i == retry - 1:
                raise
            time.sleep(2 + i)


def batch(calls):
    """calls: list of (method, params). Returns list of raw response dicts in order."""
    out = []
    for i in range(0, len(calls), 60):
        chunk = calls[i:i + 60]
        payload = [{"jsonrpc": "2.0", "id": j + 1, "method": m, "params": p} for j, (m, p) in enumerate(chunk)]
        res = post(payload)
        byid = {r["id"]: r for r in res}
        out.extend([byid.get(j + 1, {"error": {"message": "missing"}}) for j in range(len(chunk))])
    return out


def pad(addr):
    return "0" * 24 + addr.lower().replace("0x", "")


def main():
    head = int(single("eth_blockNumber", []), 16)
    pin = head
    # find a block header we can read
    for attempt in range(10):
        hdr = single("eth_getBlockByNumber", [hex(pin), False])
        if hdr is not None:
            break
        pin -= 1
        time.sleep(1)
    header = hdr
    gas_price = single("eth_gasPrice", [])
    chain_id = single("eth_chainId", [])

    code = single("eth_getCode", [IMPL, hex(pin)])
    (OUT / "impl_runtime_code.hex").write_text(code + "\n")
    codehash = subprocess.check_output(["cast", "keccak", code], text=True).strip()
    codes = {}
    for label, addr in [("proxy", PROXY), ("old_impl", OLD_IMPL), ("fitfi", FITFI)]:
        c = single("eth_getCode", [addr, hex(pin)])
        codes[label] = {"address": addr, "size_bytes": (len(c) - 2) // 2, "codehash": subprocess.check_output(["cast", "keccak", c], text=True).strip() if len(c) > 2 else None}

    calls = []  # (label, method, params)
    def add(label, method, params):
        calls.append((label, method, params))

    add("chainId", "eth_chainId", [])
    add("gasPrice", "eth_gasPrice", [])
    add("impl_slot0", "eth_getStorageAt", [IMPL, "0x0", hex(pin)])
    add("impl_slot0xfb", "eth_getStorageAt", [IMPL, "0xfb", hex(pin)])
    add("impl_lootbox", "eth_call", [{"to": IMPL, "data": "0x64fde57c"}, hex(pin)])
    add("impl_hasRole_default_admin_attacker", "eth_call", [{"to": IMPL, "data": "0x91d14854" + "00" * 32 + pad("0x000000000000000000000000000000000000bEEF")}, hex(pin)])
    add("impl_hasRole_default_admin_owner", "eth_call", [{"to": IMPL, "data": "0x91d14854" + "00" * 32 + pad("0xEF9407e0c2D14a2Af019925C6A92949a40e65923")}, hex(pin)])
    add("impl_initialize_ethcall_attacker", "eth_call", [{"from": "0x000000000000000000000000000000000000bEEF", "to": IMPL, "data": "0xc4d66de8" + "00" * 32}, hex(pin)])
    add("impl_withdraw_before_init_ethcall", "eth_call", [{"from": "0x000000000000000000000000000000000000bEEF", "to": IMPL, "data": "0xf3fef3a3" + pad(FITFI) + hex(1)[2:].zfill(64)}, hex(pin)])
    add("proxy_initialize_ethcall", "eth_call", [{"from": "0x000000000000000000000000000000000000bEEF", "to": PROXY, "data": "0xc4d66de8" + "00" * 32}, hex(pin)])
    add("proxy_slot0", "eth_getStorageAt", [PROXY, "0x0", hex(pin)])
    add("old_impl_slot0", "eth_getStorageAt", [OLD_IMPL, "0x0", hex(pin)])
    add("old_impl_initialize_ethcall", "eth_call", [{"from": "0x000000000000000000000000000000000000bEEF", "to": OLD_IMPL, "data": "0xc4d66de8" + "00" * 32}, hex(pin)])
    for label, addr in [("impl", IMPL), ("proxy", PROXY), ("old_impl", OLD_IMPL), ("proxyadmin", PROXYADMIN), ("staking_proxy", STAKING), ("fitfi_token_contract", FITFI)]:
        add("fitfi_balance_" + label, "eth_call", [{"to": FITFI, "data": "0x70a08231" + pad(addr)}, hex(pin)])
    add("fitfi_total_supply", "eth_call", [{"to": FITFI, "data": "0x18160ddd"}, hex(pin)])
    add("pangolin_getReserves", "eth_call", [{"to": PANGA_PAIR, "data": "0x0902f1ac"}, hex(pin)])
    quote_data = "0xd06ca61f" + hex(11505673000000000000000)[2:].zfill(64) + hex(64)[2:].zfill(64) + hex(2)[2:].zfill(64) + pad(FITFI) + pad(WAVAX)
    add("pangolin_getAmountsOut_11505.673_FITFI_to_WAVAX", "eth_call", [{"to": PANGA_ROUTER, "data": quote_data}, hex(pin)])
    # impl balances of other tokens
    for sym, (tok, dec) in TOKENS.items():
        if sym == "FITFI":
            continue
        add("impl_balance_" + sym, "eth_call", [{"to": tok, "data": "0x70a08231" + pad(IMPL)}, hex(pin)])
    # sibling owner/paused checks
    add("proxyadmin_owner", "eth_call", [{"to": PROXYADMIN, "data": "0x8da5cb5b"}, hex(pin)])
    add("staking_owner", "eth_call", [{"to": STAKING, "data": "0x8da5cb5b"}, hex(pin)])
    add("dist_0x0be6_paused", "eth_call", [{"to": "0x0be687ba30a1902a3e032a1c348bffb424c238d1", "data": "0x5c975abb"}, hex(pin)])
    add("dist_0xce3688_paused", "eth_call", [{"to": "0xce36884c6e0def866f22bbf00cee4d3919979b56", "data": "0x5c975abb"}, hex(pin)])
    wdata = "0x06b091f9" + pad(FITFI) + hex(1)[2:].zfill(64)
    for label, addr in [("dist_0x0be6", "0x0be687ba30a1902a3e032a1c348bffb424c238d1"), ("dist_0xce3688", "0xce36884c6e0def866f22bbf00cee4d3919979b56"), ("proxy_0x2df7", PROXY), ("staking_0x66f1", STAKING)]:
        add("withdrawTokens_" + label, "eth_call", [{"from": "0x000000000000000000000000000000000000bEEF", "to": addr, "data": wdata}, hex(pin)])

    inv = json.load(open("research/campaigns/remaining-defi-categories/waves/wave_64/work/step-app/evidence/inventory_lineage.json"))["inventory"]
    avax_addrs = [x["address"] for x in inv if x.get("chain") == "avalanche"]
    # inventory requests
    inv_calls = []
    for a in avax_addrs:
        inv_calls.append((a, "eth_getCode", [a, hex(pin)]))
        inv_calls.append((a, "eth_getStorageAt", [a, "0x0", hex(pin)]))
        inv_calls.append((a, "eth_call", [{"from": "0x000000000000000000000000000000000000bEEF", "to": a, "data": "0xc4d66de8" + "00" * 32}, hex(pin)]))
        inv_calls.append((a, "eth_getBalance", [a, hex(pin)]))
        for sym, (tok, dec) in TOKENS.items():
            inv_calls.append((a, "eth_call", [{"to": tok, "data": "0x70a08231" + pad(a)}, hex(pin)]))

    all_calls = [(m, p) for _, m, p in calls] + [(m, p) for _, m, p in inv_calls]
    responses = batch(all_calls)

    state_calls = []
    for (label, method, params), resp in zip(calls, responses[:len(calls)]):
        item = {"label": label, "method": method, "params": params}
        if "result" in resp:
            item["result"] = resp["result"]
        else:
            item["error"] = resp.get("error")
        state_calls.append(item)

    # decode selected
    def find(label):
        for c in state_calls:
            if c["label"] == label:
                return c
        return None
    def dec_uint(label):
        c = find(label)
        if not c or "result" not in c or not c["result"].startswith("0x") or c["result"] == "0x":
            return 0
        return int(c["result"], 16)

    fitfi_bal = {}
    for label in ["impl", "proxy", "old_impl", "proxyadmin", "staking_proxy", "fitfi_token_contract"]:
        v = dec_uint("fitfi_balance_" + label)
        fitfi_bal[label] = {"raw": find("fitfi_balance_" + label).get("result"), "wei": str(v), "ui": v / 1e18}
    other_bal = {}
    for sym in TOKENS:
        if sym == "FITFI":
            continue
        v = dec_uint("impl_balance_" + sym)
        if v:
            other_bal[sym] = {"token": TOKENS[sym][0], "raw": find("impl_balance_" + sym).get("result"), "ui": v / 10**TOKENS[sym][1]}

    state = {
        "rpc": RPC,
        "head_at_query": head,
        "pinned_block": pin,
        "pinned_block_hex": hex(pin),
        "block_header": {k: header.get(k) for k in ["number", "hash", "parentHash", "timestamp", "baseFeePerGas", "gasUsed", "gasLimit"]},
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(int(header.get("timestamp"), 16))),
        "chainId_result": find("chainId"),
        "gasPrice_result": find("gasPrice"),
        "impl": {"address": IMPL, "code_hex_file": "impl_runtime_code.hex", "code_size_bytes": (len(code) - 2) // 2, "codehash": codehash},
        "codes": codes,
        "calls": state_calls,
        "fitfi_balances": fitfi_bal,
        "fitfi_total_supply": {"raw": find("fitfi_total_supply").get("result"), "ui": dec_uint("fitfi_total_supply") / 1e18},
        "impl_other_token_balances_nonzero": other_bal,
        "pangolin_getAmountsOut_result": find("pangolin_getAmountsOut_11505.673_FITFI_to_WAVAX"),
        "pangolin_getReserves_result": find("pangolin_getReserves"),
        "quote_calldata": quote_data,
    }
    (OUT / "raw_avax_state_pin.json").write_text(json.dumps(state, indent=1))

    # inventory output
    inv_out = []
    idx = len(calls)
    for a in avax_addrs:
        n = 3 + 1 + len(TOKENS)
        chunk = inv_calls[idx:idx + n]
        resp = responses[idx:idx + n]
        idx += n
        code_r = resp[0]
        slot_r = resp[1]
        init_r = resp[2]
        eth_r = resp[3]
        bals = {}
        for j, (sym, (tok, dec)) in enumerate(TOKENS.items()):
            rr = resp[4 + j]
            raw = rr.get("result")
            try:
                val = int(raw, 16) if raw and raw != "0x" else 0
            except Exception:
                val = 0
            if val:
                bals[sym] = {"raw": raw, "ui": val / 10**dec}
        code = code_r.get("result", "0x")
        eth_raw = eth_r.get("result", "0x0")
        inv_out.append({
            "address": a,
            "code_size_bytes": (len(code) - 2) // 2 if code.startswith("0x") else 0,
            "slot0": slot_r.get("result"),
            "initialize_ethcall": init_r,
            "eth_wei": str(int(eth_raw, 16)) if isinstance(eth_raw, str) and eth_raw.startswith("0x") else eth_raw,
            "token_balances_nonzero": bals,
        })
    (OUT / "raw_inventory_balances_pin.json").write_text(json.dumps({"pinned_block": pin, "addresses": inv_out}, indent=1))
    print(json.dumps({"pinned_block": pin, "block_hash": header.get("hash"), "timestamp_utc": state["timestamp_utc"], "codehash": codehash, "impl_slot0": find("impl_slot0").get("result"), "impl_fitfi": fitfi_bal["impl"], "getAmountsOut": state["pangolin_getAmountsOut_result"], "other_balances": other_bal}, indent=1))


if __name__ == "__main__":
    main()
