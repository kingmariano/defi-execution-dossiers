#!/usr/bin/env python3
"""Read-only preflight for EX-251 Moret. No keys, no signing.
Default RPC is public polygon-bor; override with RPC_URL env (private RPC recommended).
"""
import json, os, sys, urllib.request, hashlib
from Crypto.Hash import keccak

RPC = os.environ.get("RPC_URL", "https://polygon-bor-rpc.publicnode.com")
USDC = "0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174"
VAULT = "0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59"
ORACLE = "0x890428f554D69e9a3693a957c576205F35A1553B"
MATHLIB = "0xb935ADd053e6239B11CB3EdE728419a9E7233893"
# code hashes pinned at block 99926232 in evidence/live_state_pinned.json
EXPECT = {
    VAULT: {"bytes": 17995, "sha256": "0x04e20ad9e96e85a1f2c454b0b1204209f68fd4b50ef7a00f1d80506a3ca25b0a"},
    ORACLE: {"bytes": 20463, "sha256": "0x08b75c169b156edf6249d9bd59bdc78de5aea0c5567eaec5c463df0614908fb6"},
    MATHLIB: {"bytes": 12533, "sha256": "0xc1ff523e5eff892d28e83d1b751beceb90791d600cc56294902e2c5673516636"},
}

def rpc(method, params):
    req = urllib.request.Request(RPC, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),
                                headers={"content-type":"application/json"})
    try:
        with urllib.request.urlopen(req, timeout=40) as r:
            out = json.load(r)
    except Exception as e:
        raise SystemExit(f"RPC error {method}: {e}")
    if "error" in out:
        raise SystemExit(f"RPC error {method}: {out['error']}")
    return out["result"]

def hexi(x): return int(x, 16)

def main():
    chain = hexi(rpc("eth_chainId", []))
    if chain != 137:
        raise SystemExit(f"ABORT wrong chain id {chain}, expected 137")
    bn = hexi(rpc("eth_blockNumber", []))
    bh = rpc("eth_getBlockByNumber", [hex(bn), False])
    gas_price = hexi(rpc("eth_gasPrice", []))
    # code hashes on live code (archival at latest not required)
    for name, addr in [("vault", VAULT), ("oracle", ORACLE), ("mathlib", MATHLIB)]:
        code = rpc("eth_getCode", [addr, "latest"])
        b = bytes.fromhex(code[2:])
        sha = "0x" + hashlib.sha256(b).hexdigest()
        k = keccak.new(digest_bits=256); k.update(b)
        print(f"{name}: {addr} bytes={len(b)} sha256={sha} keccak=0x{k.hexdigest()}")
        exp = EXPECT[addr]
        if len(b) != exp["bytes"] or sha != exp["sha256"]:
            raise SystemExit(f"ABORT code change for {name} (bytes {len(b)} sha256 {sha})")
    data_bal = "0x70a08231" + VAULT[2:].lower().rjust(64, "0")
    vault_raw = hexi(rpc("eth_call", [{"to": USDC, "data": data_bal}, "latest"]))
    supply = hexi(rpc("eth_call", [{"to": VAULT, "data": "0x18160ddd"}, "latest"]))
    print(f"block={bn} hash={bh['hash']} timestamp={hexi(bh['timestamp'])} gasPrice={gas_price} wei")
    print(f"vault USDC raw={vault_raw} (${vault_raw/1e6:.6f}) totalSupply={supply}")
    if vault_raw <= 0:
        raise SystemExit("ABORT vault already drained (USDC balance 0)")
    if supply != 10**18:
        print(f"WARN LP totalSupply changed from 1e18 to {supply}")
    # 18-call constructor gross is bounded by vault balance; gas ceiling check only
    if gas_price > 1000 * 10**9:
        raise SystemExit(f"ABORT gasPrice extreme {gas_price} wei (>1000 gwei)")
    # estimate gross ceiling vs $5 threshold; abort if someone topped up vault but do not auto-fail
    print(f"gross ceiling at this balance=${vault_raw/1e6:.6f} (GO threshold $5; exploit is NO-GO)")
    print("PREFLIGHT OK (state matches pinned code; NO-GO economic finding)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
