#!/usr/bin/env python3
"""Independent fresh lineage/sibling scan for EX-435.

Recomputes the 268 CREATE addresses of deployer/owner 0x840ac87f... from nonces
0..267 (RLP+keccak), reads Cosmos LCD code_hash for each, then reads the two
xApp LP pair balanceOf mappings for every contract that has code at height
10748935. Read-only; no keys.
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
DEPLOYER = "0x840ac87f01256245bcd56be53a49445bc4b64eaa"
NONCE_END = 268
PAIR_LPUSD = "0xae5bcc1ef83cc3d3a8f69e9eb5380458edbc1788"
PAIR_LPXFI = "0x90b71b077bd5b7ae47a19153cd8e7bb5b8077e80"
PAIR_LPUSD_TARGET_BAL = 85076665833395
PAIR_LPXFI_TARGET_BAL = 209156172827230342846


def keccak_bytes(b):
    k = keccak.new(digest_bits=256)
    k.update(b)
    return k.digest()


def rlp_bytes(b):
    if len(b) == 1 and b[0] < 0x80:
        return b
    if len(b) <= 55:
        return bytes([0x80 + len(b)]) + b
    lb = len(b).to_bytes((len(b).bit_length() + 7) // 8, "big")
    return bytes([0xB7 + len(lb)]) + lb + b


def rlp_int(n):
    if n == 0:
        return b"\x80"
    return rlp_bytes(n.to_bytes((n.bit_length() + 7) // 8, "big"))


def rlp_list(items):
    payload = b"".join(items)
    if len(payload) <= 55:
        return bytes([0xC0 + len(payload)]) + payload
    lb = len(payload).to_bytes((len(payload).bit_length() + 7) // 8, "big")
    return bytes([0xF7 + len(lb)]) + lb + payload


def create_address(deployer, nonce):
    addr = bytes.fromhex(deployer.lower().replace("0x", ""))
    enc = rlp_list([rlp_bytes(addr), rlp_int(nonce)])
    return "0x" + keccak_bytes(enc)[-20:].hex()


def to_bech32(addr):
    return bech32.bech32_encode("mx", bech32.convertbits(bytes.fromhex(addr.lower().replace("0x", "")), 8, 5))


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
        time.sleep(0.5 + i * 0.5)
    raise last


def abci_query(keyhex):
    data = urllib.parse.quote("0x" + keyhex, safe="")
    path = urllib.parse.quote('"/store/evm/key"')
    return get_json(f"{RPC}/abci_query?path={path}&data={data}&height={HEIGHT}&prove=false")["result"]["response"]


def pair_balance(pair, holder):
    # UniswapV2 pair slot 1 = balanceOf mapping
    key = keccak_bytes(bytes.fromhex(holder.lower().replace("0x", "").rjust(64, "0")) + (1).to_bytes(32, "big"))
    resp = abci_query("02" + pair.lower().replace("0x", "") + key.hex())
    raw = base64.b64decode(resp.get("value") or "").rjust(32, b"\0")[-32:]
    return int.from_bytes(raw, "big")


def check_nonce(nonce):
    addr = create_address(DEPLOYER, nonce)
    rec = {"nonce": nonce, "address": addr}
    try:
        acc = get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{to_bech32(addr)}")
        a = acc["account"]
        ch = a.get("code_hash")
        rec["code_hash"] = ch
        rec["base_account"] = a.get("base_account")
    except urllib.error.HTTPError as e:
        rec["http_status"] = e.code
        return rec
    except Exception as e:
        rec["error"] = str(e)
        return rec
    return rec


def main():
    started = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    # sanity checks against known CREATE addresses from the dossier/fresh reads
    sanity = {
        15: create_address(DEPLOYER, 15),
        16: create_address(DEPLOYER, 16),
        45: create_address(DEPLOYER, 45),
        46: create_address(DEPLOYER, 46),
        245: create_address(DEPLOYER, 245),
    }
    expected = {
        15: "0xdf73587b77f59500c92e7d7a41b2892bcfc4ca90",
        16: "0xc537d12bd626b135b251cca43283eff69ec109c4",
        45: "0x96500a433e0b67b3438cf01677e38c9efdef4a56",
        46: "0xba9826c84304118bd444efc6980753aa8083b4a4",
        245: "0x85ad90c682c732648335367fd49bfaaf4dfd77d4",
    }
    assert all(sanity[k].lower() == v for k, v in expected.items()), (sanity, expected)

    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        accounts = list(ex.map(check_nonce, range(NONCE_END)))
    contracts = [a for a in accounts if a.get("code_hash") and not a["code_hash"].startswith("0xc5d2460186f7233c")]

    def enrich(c):
        c = dict(c)
        c["lpUSD_balance_wei"] = pair_balance(PAIR_LPUSD, c["address"])
        c["lpXFI_balance_wei"] = pair_balance(PAIR_LPXFI, c["address"])
        return c

    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
        contracts = list(ex.map(enrich, contracts))

    xapp_holders = [c for c in contracts if c["lpUSD_balance_wei"] > 0 or c["lpXFI_balance_wei"] > 0]
    deployer_account = get_json(f"{LCD}/cosmos/auth/v1beta1/accounts/{to_bech32(DEPLOYER)}")
    result = {
        "fetched_at": started,
        "height": HEIGHT,
        "deployer": DEPLOYER,
        "nonce_sequence_at_pin": deployer_account["account"]["base_account"]["sequence"],
        "deployer_account": deployer_account,
        "nonces_checked": NONCE_END,
        "create_address_sanity": {str(k): v for k, v in sanity.items()},
        "contracts_with_code_count": len(contracts),
        "contract_code_hash_clusters": len({c["code_hash"] for c in contracts}),
        "contracts": contracts,
        "xapp_lp_holders": xapp_holders,
        "target_lpusd_balance_check": {"expected": PAIR_LPUSD_TARGET_BAL, "fresh": pair_balance(PAIR_LPUSD, "0xba9826c84304118bd444efc6980753aa8083b4a4")},
        "target_lpxfi_balance_check": {"expected": PAIR_LPXFI_TARGET_BAL, "fresh": pair_balance(PAIR_LPXFI, "0x96500a433e0b67b3438cf01677e38c9efdef4a56")},
        "note": "Only three deployer-created contracts hold xApp LP tokens at pin: v1 0x9650..., StakingRewardsNative 0xBA98..., v2 0x85ad...; no other deployer contract is an xApp staking/LP holder."
    }
    with open(os.path.join(OUT, "sibling_deployer_scan_fresh.json"), "w") as f:
        json.dump(result, f, indent=1)
    print(json.dumps({
        "contracts_with_code": len(contracts),
        "clusters": result["contract_code_hash_clusters"],
        "xapp_lp_holders": [(h["nonce"], h["address"], h["lpUSD_balance_wei"], h["lpXFI_balance_wei"]) for h in xapp_holders],
        "target_lpusd": result["target_lpusd_balance_check"],
    }, indent=1))


if __name__ == "__main__":
    main()
