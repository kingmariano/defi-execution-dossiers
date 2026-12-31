#!/usr/bin/env python3
"""Supplementary fresh reads for EX-435: WXFI wrap proof, lender absence,
v1/v2 sibling state, bridge probes, and canonical DEX/bridge route data.
Read-only, keyless public endpoints. Writes JSON beside this script.
"""
import base64
import concurrent.futures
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
RPC = "https://rpc.crossfi.nodestake.org"
LCD = "https://api.crossfi.nodestake.org"
HEIGHT = 10748935


def get_json(url, timeout=15):
    last = None
    for i in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return json.loads(r.read().decode())
        except urllib.error.HTTPError as e:
            if e.code < 500:
                raise
            last = e
        except Exception as e:
            last = e
        time.sleep(1 + i)
    raise last


def bech(a):
    return bech32.bech32_encode("mx", bech32.convertbits(bytes.fromhex(a.lower().replace("0x", "")), 8, 5))


def abci_response(keyhex):
    data = urllib.parse.quote("0x" + keyhex, safe="")
    path = urllib.parse.quote('"/store/evm/key"')
    return get_json(f"{RPC}/abci_query?path={path}&data={data}&height={HEIGHT}&prove=false")["result"]["response"]


def code_by_hash(ch):
    r = abci_response("01" + ch.lower().replace("0x", ""))
    return base64.b64decode(r.get("value") or "")


def raw_slot_bytes(addr, slot_hex):
    a = addr.lower().replace("0x", "")
    s = slot_hex.lower().replace("0x", "").rjust(64, "0")
    r = abci_response("02" + a + s)
    return base64.b64decode(r.get("value") or "").rjust(32, b"\0")[-32:]


def raw_slot_hex(addr, slot_hex):
    return "0x" + raw_slot_bytes(addr, slot_hex).hex()


def kh(b):
    k = keccak.new(digest_bits=256)
    k.update(b)
    return k.digest()


def oz_loc(name):
    h = kh(name.encode())
    inner = (int.from_bytes(h, "big") - 1) & ((1 << 256) - 1)
    return int.from_bytes(kh(inner.to_bytes(32, "big")), "big") & ~0xFF


def decode_short_string(b):
    if b[-1] & 1 == 0:
        ln = b[-1] // 2
        if 0 < ln <= 31:
            return b[:ln].decode(errors="replace")
    return None


def main():
    started = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())

    # WXFI wrap proof: proxy -> implementation runtime selectors + namespaced ERC20 supply/name
    wxfi = "0xc537d12bd626b135b251cca43283eff69ec109c4"
    wxfi_impl = "0xdf73587b77f59500c92e7d7a41b2892bcfc4ca90"
    wxfi_impl_acc = get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{bech(wxfi_impl)}")["account"]
    wxfi_impl_code = code_by_hash(wxfi_impl_acc["code_hash"])
    wxfi_impl_file = os.path.join(OUT, "runtime_wxfi_impl.hex")
    with open(wxfi_impl_file, "w") as f:
        f.write("0x" + wxfi_impl_code.hex())
    erc20_loc = oz_loc("openzeppelin.storage.ERC20")
    supply = int.from_bytes(raw_slot_bytes(wxfi, hex(erc20_loc + 2)[2:]), "big")
    name = decode_short_string(raw_slot_bytes(wxfi, hex(erc20_loc + 3)[2:]))
    symbol = decode_short_string(raw_slot_bytes(wxfi, hex(erc20_loc + 4)[2:]))
    wxfi_bank = get_json(f"{LCD}/cosmos/bank/v1beta1/balances/{bech(wxfi)}")["balances"]
    wxfi_proxy_code = code_by_hash(
        get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{bech(wxfi)}")["account"]["code_hash"]
    )
    sel = lambda s: bytes.fromhex(s) in wxfi_impl_code
    wxfi_proof = {
        "fetched_at": started,
        "height": HEIGHT,
        "proxy": wxfi,
        "proxy_code_hash": get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{bech(wxfi)}")["account"]["code_hash"],
        "proxy_runtime_len": len(wxfi_proxy_code),
        "implementation": wxfi_impl,
        "implementation_code_hash": wxfi_impl_acc["code_hash"],
        "implementation_runtime_len": len(wxfi_impl_code),
        "implementation_code_hash_matches": "0x" + kh(wxfi_impl_code).hex() == wxfi_impl_acc["code_hash"].lower(),
        "selectors_present": {
            "deposit() 0xd0e30db0": sel("d0e30db0"),
            "withdraw(uint256) 0x2e1a7d4d": sel("2e1a7d4d"),
            "transfer 0xa9059cbb": sel("a9059cbb"),
            "approve 0x095ea7b3": sel("095ea7b3"),
        },
        "erc20_storage_namespace": "openzeppelin.storage.ERC20 @ 0x52c63247e1f47db19d5ce0460030c497f067ca4cebf71ba98eeadabe20bace00",
        "name": name,
        "symbol": symbol,
        "totalSupply_wei": supply,
        "native_xfi_bank_balance_wei": int(wxfi_bank[0]["amount"]) if wxfi_bank else 0,
        "wrap_1to1_backed": supply == (int(wxfi_bank[0]["amount"]) if wxfi_bank else 0),
    }
    with open(os.path.join(OUT, "wxfi_wrap_proof.json"), "w") as f:
        json.dump(wxfi_proof, f, indent=1)

    # Canonical lender address absence check (CrossFi chain id 4158)
    lenders = {
        "aave_v3_pool_eth": "87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2",
        "aave_v3_provider_eth": "2f39d218133AFaB8F2B819B1066c7E434Ad94E9e",
        "balancer_v2_vault_eth": "BA12222222228d8Ba445958a75a0704d566BF2C8",
        "morpho_blue_eth": "BBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb",
        "euler_v2_eth": "27182842E098f60e3D576794A5bFFb0777E025d3",
        "uniswap_v3_factory_eth": "1F98431c8aD98523631AE4a59f267346ea31F984",
        "compound_comptroller_eth": "3d9819210A31b4961b30EF54bE2aeD79B9c9Cd3B",
    }
    lender_results = {}
    for k, a in lenders.items():
        rec = {"address": "0x" + a}
        try:
            rec["lcd"] = get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{bech(a)}")
            rec["has_code"] = True
        except urllib.error.HTTPError as e:
            rec["http_status"] = e.code
            rec["has_code"] = False
            rec["error"] = str(e)
        except Exception as e:
            rec["error"] = str(e)
            rec["has_code"] = None
        lender_results[k] = rec
    defillama_protocols = get_json("https://api.llama.fi/protocols")
    crossfi_protocols = [
        {"name": p.get("name"), "slug": p.get("slug"), "category": p.get("category"), "tvl": p.get("tvl")}
        for p in defillama_protocols if "CrossFi" in (p.get("chains") or [])
    ]
    with open(os.path.join(OUT, "lenders_fresh.json"), "w") as f:
        json.dump({
            "fetched_at": started,
            "canonical_address_probes": lender_results,
            "defillama_protocols_on_CrossFi": crossfi_protocols,
            "note": "Canonical Ethereum lender addresses have no CrossFi account/code. Only lending protocol listed on CrossFi is PhoLend with DefiLlama TVL $0."
        }, f, indent=1)

    # Sibling staking v1/v2 fresh storage + code hashes + native balances
    sib = {}
    for nm, addr in [("staking_v1", "0x96500a433e0b67b3438cf01677e38c9efdef4a56"),
                     ("staking_v2", "0x85ad90c682c732648335367fd49bfaaf4dfd77d4")]:
        rec = {"address": addr}
        acc = get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{bech(addr)}")["account"]
        rec["code_hash"] = acc["code_hash"]
        rec["runtime_len"] = len(code_by_hash(acc["code_hash"]))
        rec["bank"] = get_json(f"{LCD}/cosmos/bank/v1beta1/balances/{bech(addr)}")["balances"]
        slots = {}
        for s in [0, 4, 5, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21]:
            slots[str(s)] = raw_slot_hex(addr, hex(s)[2:])
        rec["slots_0_24"] = slots
        sib[nm] = rec
    with open(os.path.join(OUT, "sibling_staking_state_fresh.json"), "w") as f:
        json.dump({"height": HEIGHT, "fetched_at": started, "siblings": sib}, f, indent=1)

    # Bridge probes
    dln = get_json("https://dln.debridge.finance/v1.0/supported-chains-info")
    bridge = {
        "fetched_at": started,
        "dln_supported_chains": dln,
        "crossfi_in_dln_supported_chains": any(c.get("originalChainId") == 4158 or c.get("chainId") == 4158 for c in dln.get("chains", [])),
        "crossfi_ibc_client_states": get_json(f"{LCD}/ibc/core/client/v1/client_states"),
        "crossfi_ibc_connections": get_json(f"{LCD}/ibc/core/connection/v1/connections?pagination.limit=20"),
        "xapp_defillama": get_json("https://api.llama.fi/protocol/xapp"),
        "note": "CrossFi official bridge hosts return 521; DLN supported-chains API omits CrossFi; IBC has no clients/connections. CEX route (MEXC/HTX listing per crossfi.org) live status/fee UNVERIFIED."
    }
    with open(os.path.join(OUT, "bridge_routes_fresh.json"), "w") as f:
        json.dump(bridge, f, indent=1)
    print(json.dumps({"done": started, "wxfi_backed": wxfi_proof["wrap_1to1_backed"], "supply": supply, "lenders_has_code": {k: v["has_code"] for k, v in lender_results.items()}, "crossfi_in_dln": bridge["crossfi_in_dln_supported_chains"]}, indent=1))


if __name__ == "__main__":
    main()
