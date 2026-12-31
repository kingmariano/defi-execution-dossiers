#!/usr/bin/env python3
"""EX-313 MegaChad /api/ipfs-mint client — guarded, NO-GO package.

Default is --dry-run: performs read-only endpoint preflight (GET 405, malformed POST 400) and
on-chain exit-cap reads; never sends a valid mint payload. --broadcast sends a valid POST only
when CONFIRM_BROADCAST and ACKNOWLEDGE_NO_GO env gates are explicitly set. No keys are required
or read by this script: the server's MINTER_PRIVATE_KEY pays gas and signs the NFT mint.
"""
import argparse, json, os, secrets, sys, urllib.error, urllib.request

ENDPOINT = "https://megachad.xyz/api/ipfs-mint"
NFT = "0x1f1eFd3476b95091B9332b2d36a24bDE12CC6296"
OWNER = "0x85bf9272DEA7dff1781F71473187b96c6f2f370C"
MC = "0x374A17bd16B5cD76aaeFC9EAF76aE07e9aF3d888"
MG = "0x11d819Dbd6e9aF0b13A54e88EA411155764e3F46"
PAIR = "0x437a433534FF6e7712D7e0A03Fa6CE577EeA1fef"
DEFAULT_METADATA = "ipfs://bafybeigdyrzt5sfp7udm7hu76uh7y26nf3efuylqabf3oclgtqy55fbzdi"
CONFIRM = "YES_I_UNDERSTAND_EX313_NO_GO"


def http(method, url, body=None, timeout=25):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"content-type": "application/json", "user-agent": "ex313-guarded/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read().decode(errors="replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")


def rpc(url, method, params):
    status, txt = http("POST", url, {"jsonrpc": "2.0", "id": 1, "method": method, "params": params})
    return json.loads(txt).get("result")


def preflight(rpc_url):
    print("EX-313 MegaChad /api/ipfs-mint preflight (NO-GO; read-only)")
    st, body = http("GET", ENDPOINT)
    print(f"  GET {ENDPOINT} -> HTTP {st}")
    assert st == 405, f"expected GET 405, got {st}"
    st, body = http("POST", ENDPOINT, {})
    print(f"  POST {{}} -> HTTP {st} {body[:80]!r}")
    assert st == 400 and "Missing required fields" in body, "expected 400 missing fields"
    st, body = http("POST", ENDPOINT, {"burnerAddress": "0x000000000000000000000000000000000000bEEF"})
    print(f"  POST partial (1 field) -> HTTP {st} {body[:80]!r}")
    assert st == 400 and "Missing required fields" in body, "unexpected partial-field response"

    cid = int(rpc(rpc_url, "eth_chainId", []), 16)
    assert cid == 4326, f"chain id {cid} != 4326"
    owner_hex = rpc(rpc_url, "eth_call", [{"to": NFT, "data": "0x8da5cb5b"}, "latest"])
    owner = "0x" + owner_hex[-40:]
    assert owner.lower() == OWNER.lower(), f"NFT owner changed: {owner}"
    def bal(tok, holder):
        r = rpc(rpc_url, "eth_call", [{"to": tok, "data": "0x70a08231" + holder[2:].lower().zfill(64)}, "latest"])
        return int(r, 16)
    pair_mc = bal(MC, PAIR) / 1e18
    pair_mg = bal(MG, PAIR) / 1e18
    print(f"  chain_id=4326 NFT.owner={owner}")
    print(f"  MegaChadLP reserves live: MC={pair_mc} MG={pair_mg}")
    print("  exit cap: selling any amount of MG into the only LP yields < 840 MC (~$0.00125);")
    print("  NFT has no observable market/bids; avoided burn 225,000 MC ~ $0.335 is not cash.")
    print("  max realizable net now = $0 (NO-GO); production valid-POST mint response UNVERIFIED (withheld).")
    if pair_mc > 1e6:
        print("  WARNING: LP MC reserve changed materially; re-run economics before any action.")
    return pair_mc, pair_mg


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", help="default; read-only preflight only")
    ap.add_argument("--broadcast", action="store_true", help="send valid POST (requires explicit env gates)")
    args = ap.parse_args()
    rpc_url = os.environ.get("RPC_URL")
    if not rpc_url:
        print("ABORT: export RPC_URL (MegaETH mainnet chain id 4326)", file=sys.stderr)
        sys.exit(2)
    preflight(rpc_url)
    if args.broadcast and not args.dry_run:
        if os.environ.get("CONFIRM_BROADCAST") != CONFIRM or os.environ.get("ACKNOWLEDGE_NO_GO") != CONFIRM:
            print(f"ABORT: broadcast requires CONFIRM_BROADCAST={CONFIRM} and ACKNOWLEDGE_NO_GO={CONFIRM}", file=sys.stderr)
            sys.exit(1)
        burner = os.environ.get("BURNER_ADDRESS", "")
        if not (burner.startswith("0x") and len(burner) == 42):
            print("ABORT: export BURNER_ADDRESS=0x... (public recipient address only)", file=sys.stderr)
            sys.exit(2)
        burn_tx = os.environ.get("BURN_TX_HASH") or "0x" + secrets.token_hex(32)
        metadata = os.environ.get("METADATA_URL", DEFAULT_METADATA)
        payload = {"burnerAddress": burner, "burnTxHash": burn_tx, "metadataUrl": metadata}
        print(f"BROADCAST: POST {ENDPOINT} with burner={burner} unique burnTxHash={burn_tx[:18]}...")
        st, body = http("POST", ENDPOINT, payload, timeout=90)
        print(f"HTTP {st} body={body[:1000]}")
        print("NOTE: this is a state-changing off-chain request; the server MINTER key signs/pays gas and mints an NFT to burnerAddress. NO-GO: expect no profitable exit.")
    else:
        print("DRY-RUN complete. No valid POST sent; no NFT minted; no funds moved.")
        print("Template only: request_template.json (placeholders). Do not broadcast as a profit strategy.")


if __name__ == "__main__":
    main()
