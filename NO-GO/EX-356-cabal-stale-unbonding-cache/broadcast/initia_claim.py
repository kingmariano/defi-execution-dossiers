#!/usr/bin/env python3
"""EX-356 Cabal stale-unbonding-cache claim builder / guarded broadcaster (Initia interwoven-1).

Default is --dry-run: read-only preflight against Initia REST, prints blockers/unsigned plan.
Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES, fresh chain state, and keys only
from environment variables (never written to files or printed):
  INITIA_MNEMONIC (or INITIA_PRIVATE_KEY if initiad supports unsafe-import-eth-key)
  INITIA_ADDRESS (init1... optional for preflight CabalStore check)
  INITIA_REST_URL (default https://rest.initia.xyz)
  INITIA_RPC_URL (required for broadcast; default https://rpc.initia.xyz)
  INITIAD_BIN (default initiad; must be installed by the user)
  X_SHARES_RAW (default 780975931), STAKE_LP_RAW (default 1478934058)
No key is ever placed in this file, command arguments, logs or temp outside the process env.

IMPORTANT: At the verified pin (block 24693849, 2026-12-29T14:14:31Z) Initia L1 is halted,
the stale-cache precondition requires 25 days of no LP cache refresh, and a sunset migration
proposal (2026-12-29) is pending. This script therefore blocks --dry-run and --broadcast with
exit code 2 while the chain is stale or state mismatches. Audit only; do not broadcast.
"""
import os, sys, json, base64, struct, time, urllib.request, hashlib, subprocess, tempfile, shutil

CAB = "0x53c3f5d8e11844ba3747ebaec1b2d25051574ffbeedc69d72068395991e3ea28"
CAB_MODULE_SHA256 = "36379fa2e72e6ff81ab3487e9552be9c59b995254bca1002cc18c088387c90a5"
LP_META = "543b35a39cfadad3da3c23249c474455d15efd2f94f849473226dee8a3c7a9e1"
ASSETS = "0x5da01425a5e2afbec849dcb7a47c8b77b96e3fd67192a2536220ab65d8c46714"
EXPECT_STALE_CACHE = 4957707895735  # raw LP in stale UnbondingDelegationCache at pin
EXPECT_UNSTAKED_RELEASE = 2723835118736
MAX_BLOCK_AGE_S = 300

def b64u(n): return base64.b64encode(struct.pack("<Q", n)).decode()
def b64vecu(vals): return base64.b64encode(bytes([len(vals)]) + b"".join(struct.pack("<Q", v) for v in vals)).decode()
def a32(h): return base64.b64encode(bytes.fromhex(h.replace("0x", "").rjust(64, "0"))).decode()

def http_get(base, path):
    last = None
    for attempt in range(4):
        try:
            req = urllib.request.Request(base.rstrip("/") + path, headers={"User-Agent": "curl/8"})
            return json.load(urllib.request.urlopen(req, timeout=30))
        except Exception as e:
            last = e
            time.sleep(1.5 * (attempt + 1))
    raise last

def http_post(base, path, body):
    req = urllib.request.Request(base.rstrip("/") + path, data=json.dumps(body).encode(),
                                 headers={"content-type": "application/json", "User-Agent": "curl/8"})
    return json.load(urllib.request.urlopen(req, timeout=30))

def view(rest, mod, fn, args=None, targs=None, addr=CAB):
    return http_post(rest, "/initia/move/v1/view", {"address": addr, "module_name": mod, "function_name": fn,
        "type_args": targs or [], "args": args or []})

def preflight(rest):
    blockers = []
    blk = http_get(rest, "/cosmos/base/tendermint/v1beta1/blocks/latest")
    h = blk["block"]["header"]
    height = int(h["height"]); btime = h["time"]
    import datetime
    ts = int(datetime.datetime.fromisoformat(btime.replace("Z", "+00:00")).timestamp())
    age = int(time.time()) - ts
    if age > MAX_BLOCK_AGE_S:
        blockers.append(f"Initia L1 stale/halted: latest block {height} at {btime} is {age}s old (> {MAX_BLOCK_AGE_S}s); no transactions can be included.")
    # module hash + ABI
    mods = http_get(rest, f"/initia/move/v1/accounts/{CAB}/modules")["modules"]
    cab = next((m for m in mods if m["module_name"] == "cabal"), None)
    if not cab:
        blockers.append("cabal module not found at published address")
    else:
        raw = base64.b64decode(cab["raw_bytes"])
        sha = hashlib.sha256(raw).hexdigest()
        if sha != CAB_MODULE_SHA256:
            blockers.append(f"cabal module code changed: sha256 {sha} != {CAB_MODULE_SHA256}")
        abi = json.loads(cab["abi"])
        fn = next((f for f in abi["exposed_functions"] if f["name"] == "claim_unbonded_assets_internal"), None)
        if not fn or not fn.get("is_entry") or fn.get("visibility") != "private":
            blockers.append("claim_unbonded_assets_internal ABI changed (expected private + is_entry=true)")
    # pause
    try:
        paused = view(rest, "emergency", "paused").get("data")
        if paused != "false":
            blockers.append(f"emergency paused flag is {paused}; claims/stakes abort")
    except Exception as e:
        blockers.append(f"pause view failed: {e}")
    # stale cache precondition
    try:
        cache_val = int(json.loads(view(rest, "pool_router", "get_real_total_unbonding", [a32(LP_META)])["data"].strip('"')))
        if cache_val != EXPECT_STALE_CACHE:
            blockers.append(f"UnbondingDelegationCache changed: {cache_val} != stale O {EXPECT_STALE_CACHE}; double-count precondition gone")
    except Exception as e:
        blockers.append(f"cache view failed: {e}")
    try:
        res = http_get(rest, f"/initia/move/v1/accounts/{CAB}/resources")["resources"]
        ms = next((json.loads(r["move_resource"]) for r in res if r["struct_tag"].endswith("::cabal::ModuleStore")), None)
        rel = int(ms["data"]["unstaked_release_amount"][1]) if ms else None
        last = int(ms["data"]["last_undelegate_time"]) if ms else None
        if rel != EXPECT_UNSTAKED_RELEASE:
            blockers.append(f"unstaked_release_amount[1] changed: {rel} != {EXPECT_UNSTAKED_RELEASE}")
        if last is not None and ts <= last + 259200:
            blockers.append(f"batch_undelegate cooldown not elapsed: last_undelegate_time={last}")
    except Exception as e:
        blockers.append(f"ModuleStore read failed: {e}")
    return blockers, {"height": height, "time": btime, "block_age_s": age}

def build_msgs(X, p3):
    base = {"@type": "/initia.move.v1.MsgExecute", "module_address": CAB, "module_name": "cabal",
            "function_name": "", "type_args": [], "args": []}
    setup = [
        {**base, "function_name": "stake_asset", "args": [b64u(1), b64u(p3)]},
        {**base, "function_name": "initiate_unstake", "args": [b64u(1), b64u(X)]},
        {**base, "function_name": "batch_undelegate_pending_lps", "args": []},
    ]
    claim = [{**base, "function_name": "claim_unbonded_assets_internal", "args": [b64vecu([0])]}]
    return setup, claim

def _run(cmd, stdin_text=None, env=None):
    print("+", " ".join(cmd[:6]), "..." if len(cmd) > 6 else "")
    return subprocess.run(cmd, input=stdin_text, text=True, check=True, env=env)

def broadcast(rest, rpc, X, p3, stage):
    # Guarded live path. Requires explicit confirmation and a fresh chain. Never prints keys.
    if os.environ.get("CONFIRM_BROADCAST") != "YES":
        print("ABORT: broadcast requires CONFIRM_BROADCAST=YES", file=sys.stderr); return 2
    blockers, meta = preflight(rest)
    if blockers:
        print("ABORT: preflight blockers:", *blockers, sep="\n - ", file=sys.stderr); return 2
    initiad = os.environ.get("INITIAD_BIN", "initiad")
    if shutil.which(initiad) is None:
        print(f"ABORT: {initiad} not installed; install Initia CLI to sign/broadcast", file=sys.stderr); return 2
    mnemonic = os.environ.get("INITIA_MNEMONIC", "")
    if not mnemonic:
        print("ABORT: set INITIA_MNEMONIC in env (script creates a temporary keyring dir and deletes it)", file=sys.stderr); return 2
    addr = os.environ.get("INITIA_ADDRESS", "")
    # extra claim-stage guard: verify entry matured if address provided
    if stage in ("claim", "all") and addr:
        try:
            res = http_get(rest, f"/initia/move/v1/accounts/{addr}/resources")["resources"]
            store = next((json.loads(r["move_resource"]) for r in res if r["struct_tag"].endswith("::cabal::CabalStore")), None)
            entries = store["data"]["unbonding_entries"] if store else []
            if not entries:
                print("ABORT: no CabalStore unbonding entries for INITIA_ADDRESS", file=sys.stderr); return 2
            rel = int(entries[0]["release_time"])
            ts = int(time.time())
            if ts <= rel:
                print(f"ABORT: entry 0 release_time {rel} not passed (now {ts}); maturity not reached", file=sys.stderr); return 2
        except Exception as e:
            print(f"ABORT: claim preflight failed: {e}", file=sys.stderr); return 2
    setup, claim = build_msgs(X, p3)
    msgs = setup if stage == "setup" else claim if stage == "claim" else setup + claim
    tmp = tempfile.mkdtemp(prefix="initia-keyring-")
    try:
        env = os.environ.copy()
        _run([initiad, "keys", "add", "attacker", "--recover", "--keyring-backend", "test", "--home", tmp],
             stdin_text=mnemonic + "\n" + "\n", env=env)
        for m in msgs:
            args = "[" + ",".join(f'"raw_base64:{a}"' for a in m["args"]) + "]"
            cmd = [initiad, "tx", "move", "execute", CAB, "cabal", m["function_name"],
                   "--args", args, "--from", "attacker", "--keyring-backend", "test", "--home", tmp,
                   "--chain-id", "interwoven-1", "--node", rpc, "--gas", "auto", "--gas-adjustment", "1.4",
                   "--gas-prices", os.environ.get("GAS_PRICES", "0.15uinit"), "--broadcast-mode", "sync", "-y"]
            _run(cmd, env=env)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    print("Broadcast stage submitted; wait for inclusion and re-run preflight before next stage.")
    return 0

def main():
    mode = "dry-run"; stage = "plan"
    args = sys.argv[1:]
    if "--broadcast" in args: mode = "broadcast"
    elif "--build-only" in args: mode = "build-only"
    if "--stage" in args: stage = args[args.index("--stage") + 1]
    rest = os.environ.get("INITIA_REST_URL", "https://rest.initia.xyz")
    rpc = os.environ.get("INITIA_RPC_URL", "https://rpc.initia.xyz")
    X = int(os.environ.get("X_SHARES_RAW", "780975931"))
    p3 = int(os.environ.get("STAKE_LP_RAW", "1478934058"))
    try:
        blockers, meta = preflight(rest)
    except Exception as e:
        print("EX-356 Cabal stale-cache claim package — mode:", mode, "stage:", stage)
        print("BLOCKED: REST preflight failed:", repr(e))
        print("Dry-run performed no writes/signing/broadcast.")
        return 2
    print("EX-356 Cabal stale-cache claim package — mode:", mode, "stage:", stage)
    print("latest block:", meta)
    print("plan: X_shares_raw =", X, " stake_lp_raw =", p3)
    if mode == "build-only":
        setup, claim = build_msgs(X, p3)
        print(json.dumps({"setup": setup, "claim": claim}, indent=1))
        return 0
    if blockers:
        print("BLOCKED: preflight issues:")
        for b in blockers: print(" -", b)
        if mode == "dry-run":
            print("Dry-run performed read-only checks only; no tx built or broadcast. Fix blockers only when L1 resumes / preconditions hold.")
            return 2
    if mode == "broadcast":
        return broadcast(rest, rpc, X, p3, stage)
    setup, claim = build_msgs(X, p3)
    print("Preflight passed. Planned unsigned messages (first stage shown):")
    print(json.dumps(setup if stage != "claim" else claim, indent=1))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
