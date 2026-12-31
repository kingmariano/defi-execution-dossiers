#!/usr/bin/env python3
"""EX-124 SuiMarket withdraw_win_event guarded executor / simulator.

Default mode is READ-ONLY dry-run via Sui GraphQL simulateTransaction.
No transaction is signed or sent unless --broadcast AND CONFIRM_BROADCAST=YES
AND a sender private key is supplied via env.

Env var names (never put secrets in files):
  SUI_GRAPHQL_URL    Sui mainnet GraphQL endpoint (default public endpoint)
  SUI_SENDER         sender address for dry-run simulation
  SUI_PRIVATE_KEY    sender private key for --broadcast only (read from env)
  CONFIRM_BROADCAST  must be exactly YES for --broadcast
"""
import argparse, json, os, sys, urllib.request

GRAPHQL = os.environ.get("SUI_GRAPHQL_URL", "https://graphql.mainnet.sui.io/graphql")
POOL = "0xab29c18b0aedff95ba2f1b59ca32e3d43df8b2275d97331cf8b65fe843cede14"
PKG2 = "0xc40b481d4c65afa956fb92655bab1875af0b4eb2da1a426b1b487711291ce5a3"
PRESETS = {
    # name: (event, event_initial_shared_version, market, market_initial_shared_version)
    "presidential": ("0xec83e443c4925fc378edf125d5b5109e3558cfe29ae791150a7c9b07f38ace7b","369075639",
                     "0x61aaac810a554817fa944f24c310a232a5f6e6a5643c837a814a4a1909b6a2aa","412319805"),
    "league": ("0x1f59bd05e8678555414f73c0bf7a7c59a732588e41d076d8a1f5787d2e0c856f","402692433",
               "0xc5359611898ce86b69b5d9ea98b66ccb4ef6cd2af65cacf9120cf14236d45b8e","369075640"),
    "own_zero": ("0x2ae32ea9e15cf45e3520048d285f525253938c176113c907a05c4f0dd387baed","412319804",
                 "0x61aaac810a554817fa944f24c310a232a5f6e6a5643c837a814a4a1909b6a2aa","412319805"),
}

def gql(query, variables):
    req = urllib.request.Request(GRAPHQL, data=json.dumps({"query": query, "variables": variables}).encode(),
                                 headers={"Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(req, timeout=60))

def build_tx(sender, preset):
    ev, evver, mk, mkver = PRESETS[preset]
    return {
        "kind": {"programmableTransaction": {
            "inputs": [
                {"kind": "SHARED", "objectId": POOL, "version": "369075638", "mutable": True, "mutability": "MUTABLE"},
                {"kind": "SHARED", "objectId": ev, "version": evver, "mutable": True, "mutability": "MUTABLE"},
                {"kind": "SHARED", "objectId": mk, "version": mkver, "mutable": True, "mutability": "MUTABLE"},
                {"kind": "SHARED", "objectId": "0x0000000000000000000000000000000000000000000000000000000000000006", "version": "1", "mutable": False, "mutability": "IMMUTABLE"},
            ],
            "commands": [{"moveCall": {
                "package": PKG2, "module": "suimarket", "function": "withdraw_win_event",
                "typeArguments": ["0x2::sui::SUI"],
                "arguments": [{"kind": "INPUT", "input": i} for i in range(4)],
            }}],
        }},
        "sender": sender,
    }

def simulate(sender, preset):
    q = """query($tx: JSON!){ simulateTransaction(transaction:$tx, checksEnabled:true, doGasSelection:true){
        effects { digest status executionError { message } balanceChangesJson events(first:20){ nodes { contents { type { repr } json } } } }
    } }"""
    return gql(q, {"tx": build_tx(sender, preset)})

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preset", choices=sorted(PRESETS), default="presidential")
    ap.add_argument("--sender", default=os.environ.get("SUI_SENDER", ""))
    ap.add_argument("--dry-run", action="store_true", default=True)
    ap.add_argument("--broadcast", action="store_true")
    args = ap.parse_args()
    if not args.sender:
        sys.exit("ABORT: set SUI_SENDER (or --sender) to the address that will send the tx")
    if args.broadcast:
        if os.environ.get("CONFIRM_BROADCAST") != "YES":
            sys.exit("ABORT: --broadcast requires CONFIRM_BROADCAST=YES in env")
        if not os.environ.get("SUI_PRIVATE_KEY"):
            sys.exit("ABORT: --broadcast requires SUI_PRIVATE_KEY in env")
        sys.exit("ABORT: broadcast path intentionally guarded for this NO-GO finding; use a Sui CLI wallet configured with the sender key to submit the exact ptb in tx.json after confirming the sender owns winning shares")
    # preflight live state
    q = """query($pool: SuiAddress!, $mk: SuiAddress!){ p: object(address:$pool){ asMoveObject { contents { json } } } m: object(address:$mk){ asMoveObject { contents { json } } } }"""
    ev, evver, mk, mkver = PRESETS[args.preset]
    st = gql(q, {"pool": POOL, "mk": mk})
    try:
        poolj = st["data"]["p"]["asMoveObject"]["contents"]["json"]
        mkj = st["data"]["m"]["asMoveObject"]["contents"]["json"]
    except Exception as exc:
        sys.exit(f"ABORT: preflight read failed: {exc} {st}")
    if poolj.get("version") != "2":
        sys.exit("ABORT: SuiMarket.version != 2")
    if mkj.get("is_yes") is None:
        sys.exit("ABORT: EventMarket is not resolved (is_yes is null)")
    r = simulate(args.sender, args.preset)
    sim = (r.get("data") or {}).get("simulateTransaction")
    print(json.dumps({"sender": args.sender, "preset": args.preset, "pool_version": poolj.get("version"),
                      "market_is_yes": mkj.get("is_yes"), "simulation": r}, indent=2))
    if not sim or sim["effects"]["status"] != "SUCCESS":
        sys.exit("ABORT: simulation did not succeed (caller likely has no winning ShareBalance for this EventMarket)")

if __name__ == "__main__":
    main()
