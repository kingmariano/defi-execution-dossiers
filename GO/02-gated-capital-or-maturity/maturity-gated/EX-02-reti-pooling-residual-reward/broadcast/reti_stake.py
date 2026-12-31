#!/usr/bin/env python3
"""
Reti Pooling residual-reward capture - Algorand mainnet guarded execution script.

SAFETY:
  * Read-only unless --broadcast is passed AND CONFIRM_BROADCAST equals
    I_UNDERSTAND_ALGORAND_MAINNET AND ALGORAND_MNEMONIC is set in the environment.
  * Default mode is dry-run/simulation (no transaction is sent).
  * No keys, mnemonics, or tokens are stored in this file. Read from env only.
  * Verifies chain genesis hash, deployed registry/pool code hashes and live pool
    preconditions before building or simulating any transaction.

Steps:
  status                     read-only state + timing + expected profit
  stake                      validator addStake group (payment + app call)
  epoch                      permissionless epochBalanceUpdate() on pools
  withdraw                   removeStake(sender, 0)
  optin --asa <id>           opt-in sender to an ASA (only needed for optional target 17)

Env:
  ALGOD_URL                  Algod REST URL (default https://mainnet-api.algonode.cloud)
  ALGOD_TOKEN                optional X-Algo-API-Token (public node ignores)
  ALGORAND_MNEMONIC          25-word mnemonic (signing / optional address derivation)
  ALGORAND_ADDRESS           optional sender address for read-only/dry-run if no mnemonic
  CONFIRM_BROADCAST          must equal I_UNDERSTAND_ALGORAND_MAINNET for --broadcast
"""
import argparse
import base64
import hashlib
import json
import math
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

try:
    from algosdk import account, encoding, logic, mnemonic
    import algosdk.transaction as txn
    from algosdk.v2client import models
except Exception as exc:  # pragma: no cover
    print("ERROR: algosdk is required. Install with: pip install algosdk", file=sys.stderr)
    raise

REGISTRY_APP_ID = 2714516089
REGISTRY_CODE_SHA256 = "e8f578bc97e9ba5a4bfdce0a2f446dc438c5a134defb49b94db81cd50773333c"
POOL_TEMPLATE_SHA256 = "a1a45e1c67c03ee4bcf3c6fe614b4020d70e40516002fb7378d71e4271000f37"
MAINNET_GENESIS_HASH = "wGHE2Pwdvd7S12BL5FaOP20EGYesN73ktiC1qzkkit8="
MAINNET_GENESIS_ID = "mainnet-v1.0"
ALGORAND_STAKING_BLOCK_DELAY = 320
AVG_ROUND_SECONDS_DEFAULT = 2.9

# validatorId -> poolAppId (single-pool, empty pool-1 targets verified at round 68104762)
TARGETS = {
    130: {"pool_app": 3070282511, "name": "validator-130", "reward_token": 0},
    151: {"pool_app": 3103283379, "name": "validator-151", "reward_token": 0},
    189: {"pool_app": 3359579899, "name": "validator-189", "reward_token": 0},
    17: {"pool_app": 2715280153, "name": "validator-17-optional-WOOF", "reward_token": 2601475944},
}
DEFAULT_TARGETS = [130, 151, 189]

ALGOD_URL = os.environ.get("ALGOD_URL", "https://mainnet-api.algonode.cloud").rstrip("/")
ALGOD_TOKEN = os.environ.get("ALGOD_TOKEN", "")


def http_json(path, method="GET", payload=None, timeout=30):
    url = ALGOD_URL + path
    headers = {"Accept": "application/json"}
    if ALGOD_TOKEN:
        headers["X-Algo-API-Token"] = ALGOD_TOKEN
    data = None
    if payload is not None:
        data = json.dumps(payload).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read()
    return json.loads(raw) if raw else {}


def get_round():
    st = http_json("/v2/status")
    return int(st["last-round"]), st


def get_block(rnd):
    return http_json(f"/v2/blocks/{rnd}")["block"]


def get_app(app_id, rnd):
    return http_json(f"/v2/applications/{app_id}?round={rnd}")


def get_account(addr, rnd):
    return http_json(f"/v2/accounts/{addr}?round={rnd}")


def get_box(app_id, name, rnd):
    q = urllib.parse.quote("b64:" + base64.b64encode(name).decode(), safe="")
    try:
        d = http_json(f"/v2/applications/{app_id}/box?name={q}&round={rnd}")
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise
    return base64.b64decode(d["value"])


def parse_global_state(app):
    out = {}
    for kv in app["params"].get("global-state", []):
        k = base64.b64decode(kv["key"]).decode(errors="replace")
        v = kv["value"]
        out[k] = v.get("uint") if v.get("type") == 2 else base64.b64decode(v.get("bytes") or "").hex()
    return out


def u64(b, o):
    return int.from_bytes(b[o : o + 8], "big")


def parse_validator_config(b):
    if not b or len(b) < 242:
        raise RuntimeError("validator box missing or too short")
    o = 0
    cfg = {}
    cfg["id"] = u64(b, o); o += 8
    cfg["owner"] = encoding.encode_address(b[o : o + 32]); o += 32
    cfg["manager"] = encoding.encode_address(b[o : o + 32]); o += 32
    cfg["nfdForInfo"] = u64(b, o); o += 8
    cfg["entryGatingType"] = b[o]; o += 1
    cfg["entryGatingAddress"] = encoding.encode_address(b[o : o + 32]); o += 32
    cfg["entryGatingAssets"] = [u64(b, o + 8 * i) for i in range(4)]; o += 32
    cfg["gatingAssetMinBalance"] = u64(b, o); o += 8
    cfg["rewardTokenId"] = u64(b, o); o += 8
    cfg["rewardPerPayout"] = u64(b, o); o += 8
    cfg["epochRoundLength"] = int.from_bytes(b[o : o + 4], "big"); o += 4
    cfg["percentToValidator"] = int.from_bytes(b[o : o + 4], "big"); o += 4
    cfg["validatorCommissionAddress"] = encoding.encode_address(b[o : o + 32]); o += 32
    cfg["minEntryStake"] = u64(b, o); o += 8
    cfg["maxAlgoPerPool"] = u64(b, o); o += 8
    cfg["poolsPerNode"] = b[o]; o += 1
    cfg["sunsettingOn"] = u64(b, o); o += 8
    cfg["sunsettingTo"] = u64(b, o); o += 8
    cfg["numPools"] = int.from_bytes(b[o : o + 2], "big"); o += 2
    cfg["totalStakers"] = u64(b, o); o += 8
    cfg["totalAlgoStaked"] = u64(b, o); o += 8
    cfg["rewardTokenHeldBack"] = u64(b, o); o += 8
    pools = []
    for i in range(24):
        pid = u64(b, o)
        ts = int.from_bytes(b[o + 8 : o + 10], "big")
        tas = u64(b, o + 10)
        o += 18
        if pid:
            pools.append({"poolId": i + 1, "poolAppId": pid, "totalStakers": ts, "totalAlgoStaked": tas})
    cfg["pools"] = pools
    return cfg


def find_staker_in_box(stakers_box, addr):
    if not stakers_box:
        return None
    addr_b = encoding.decode_address(addr)
    n = len(stakers_box) // 64
    for i in range(n):
        o = i * 64
        if stakers_box[o : o + 32] == addr_b:
            return {
                "slot": i,
                "balance": u64(stakers_box, o + 32),
                "totalRewarded": u64(stakers_box, o + 40),
                "rewardTokenBalance": u64(stakers_box, o + 48),
                "entryRound": u64(stakers_box, o + 56),
            }
    return None


def check_chain_and_code(rnd):
    blk = get_block(rnd)
    if blk.get("gh") != MAINNET_GENESIS_HASH or blk.get("gen") != MAINNET_GENESIS_ID:
        raise RuntimeError(f"WRONG CHAIN: gh={blk.get('gh')} gen={blk.get('gen')} (expected Algorand mainnet)")
    app = get_app(REGISTRY_APP_ID, rnd)
    code_hash = hashlib.sha256(base64.b64decode(app["params"]["approval-program"])).hexdigest()
    if code_hash != REGISTRY_CODE_SHA256:
        raise RuntimeError(f"Registry code hash mismatch: {code_hash}")
    tmpl = get_box(REGISTRY_APP_ID, b"poolTemplateApprovalBytes", rnd)
    if not tmpl or hashlib.sha256(tmpl).hexdigest() != POOL_TEMPLATE_SHA256:
        raise RuntimeError("Pool template hash mismatch")
    return blk


def avg_block_seconds(rnd):
    try:
        b0 = get_block(rnd)
        b1 = get_block(max(1, rnd - 100))
        dt = int(b0["ts"]) - int(b1["ts"])
        dr = rnd - max(1, rnd - 100)
        if dt > 0 and dr > 0 and 0.5 <= dt / dr <= 10:
            return dt / dr
    except Exception:
        pass
    return AVG_ROUND_SECONDS_DEFAULT


def inspect_target(vid, rnd, round_ts):
    meta = TARGETS.get(vid)
    if not meta:
        raise RuntimeError(f"unknown target validator id {vid}")
    pid = meta["pool_app"]
    pool_app = get_app(pid, rnd)
    pgs = parse_global_state(pool_app)
    pool_addr = logic.get_application_address(pid)
    pacct = get_account(pool_addr, rnd)
    vbox = get_box(REGISTRY_APP_ID, b"v" + vid.to_bytes(8, "big"), rnd)
    vcfg = parse_validator_config(vbox)
    stakers_box = get_box(pid, b"stakers", rnd)
    balance = int(pacct.get("amount", 0))
    minbal = int(pacct.get("min-balance", 0))
    staked = int(pgs.get("staked", 0))
    surplus = balance - minbal - staked
    net_reward = surplus * (1_000_000 - vcfg["percentToValidator"]) // 1_000_000
    L = vcfg["epochRoundLength"]
    entry_round = rnd + 1 + ALGORAND_STAKING_BLOCK_DELAY
    first_boundary = (entry_round // L + 1) * L
    full_boundary = first_boundary + L
    time_in_pool_first = first_boundary - entry_round
    first_pct = min(1000, (time_in_pool_first * 1000) // L)
    info = {
        "validator_id": vid,
        "name": meta["name"],
        "pool_app_id": pid,
        "pool_address": pool_addr,
        "pool_global_state": pgs,
        "pool_balance_microalgo": balance,
        "pool_min_balance_microalgo": minbal,
        "surplus_microalgo": surplus,
        "surplus_algo": surplus / 1e6,
        "net_reward_microalgo_if_full": net_reward,
        "net_reward_algo_if_full": net_reward / 1e6,
        "min_entry_microalgo": int(vcfg["minEntryStake"]),
        "min_entry_algo": vcfg["minEntryStake"] / 1e6,
        "reward_token_id": vcfg["rewardTokenId"],
        "reward_token_supported_in_default": vcfg["rewardTokenId"] == 0,
        "epoch_round_length": L,
        "percent_to_validator": vcfg["percentToValidator"],
        "entry_gating_type": vcfg["entryGatingType"],
        "sunsetting_on": vcfg["sunsettingOn"],
        "num_pools": vcfg["numPools"],
        "validator_pools": vcfg["pools"],
        "stakers_box_present": stakers_box is not None,
        "stakers_box_len": len(stakers_box) if stakers_box else None,
        "current_round": rnd,
        "entry_round_if_staked_now": entry_round,
        "first_boundary_round": first_boundary,
        "first_boundary_days": (first_boundary - rnd) * avg_block_seconds(rnd) / 86400,
        "first_boundary_expected_pct": first_pct / 10.0,
        "full_boundary_round": full_boundary,
        "full_boundary_days": (full_boundary - rnd) * avg_block_seconds(rnd) / 86400,
        "pool_loaded_code_sha256": hashlib.sha256(base64.b64decode(pool_app["params"]["approval-program"])).hexdigest(),
        "checks": {},
    }
    ch = info["checks"]
    ch["code_hash_ok"] = info["pool_loaded_code_sha256"] == POOL_TEMPLATE_SHA256
    ch["creator_registry_ok"] = int(pgs.get("creatorApp", 0)) == REGISTRY_APP_ID
    ch["validator_id_ok"] = int(pgs.get("validatorId", 0)) == vid
    ch["pool_id_1_ok"] = int(pgs.get("poolId", 0)) == 1
    ch["single_pool_ok"] = vcfg["numPools"] == 1 and len(vcfg["pools"]) == 1 and vcfg["pools"][0]["poolAppId"] == pid
    ch["empty_ok"] = int(pgs.get("numStakers", 1)) == 0 and staked == 0
    ch["gating_none_ok"] = vcfg["entryGatingType"] == 0
    ch["not_sunset_ok"] = vcfg["sunsettingOn"] == 0 or vcfg["sunsettingOn"] > round_ts
    ch["min_entry_matches_ok"] = int(vcfg["minEntryStake"]) == int(pgs.get("minEntryStake", 0))
    ch["stakers_box_ok"] = stakers_box is not None and len(stakers_box) == 6400 * 2
    ch["surplus_positive_ok"] = surplus > 1_000_000
    ch["reward_token_zero_ok"] = vcfg["rewardTokenId"] == 0 or vid in TARGETS
    info["ok"] = all(ch.values())
    info["hard_ok"] = all(v for k, v in ch.items() if k != "reward_token_zero_ok")
    return info


def load_sender(require_signing):
    mnem = os.environ.get("ALGORAND_MNEMONIC", "").strip()
    addr_env = os.environ.get("ALGORAND_ADDRESS", "").strip()
    if mnem:
        sk = mnemonic.to_private_key(mnem)
        addr = account.address_from_private_key(sk)
        if addr_env and addr_env != addr:
            raise RuntimeError("ALGORAND_ADDRESS does not match ALGORAND_MNEMONIC")
        return addr, sk
    if require_signing:
        raise RuntimeError("ALGORAND_MNEMONIC env var is required for --broadcast signing")
    if addr_env:
        encoding.decode_address(addr_env)
        return addr_env, None
    raise RuntimeError("Set ALGORAND_MNEMONIC (signing/dry-run) or ALGORAND_ADDRESS (dry-run) in env")


def suggested_params(clientless=True):
    # use algod /v2/transactions/params
    p = http_json("/v2/transactions/params")
    from algosdk.v2client.models import SuggestedParams
    return SuggestedParams(
        fee=int(p.get("fee", 1000)),
        first=int(p["last-round"]) + 1,
        last=int(p["last-round"]) + int(p.get("txn-pool-size", 1000)) // 1 if False else int(p["last-round"]) + 100,
    ) if False else p


def sp_obj(flat_fee=1000, last_round=None):
    p = http_json("/v2/transactions/params")
    first = int(p["last-round"]) + 1
    sp = txn.SuggestedParams(
        fee=int(flat_fee),
        first=first,
        last=first + 100,
        gh=p["genesis-hash"],
        flat_fee=True,
    )
    return sp


def sel(sig):
    return hashlib.new("sha512_256", sig.encode()).digest()[:4]


def abi_u64(n):
    return int(n).to_bytes(8, "big")


def abi_addr(a):
    return encoding.decode_address(a)


def abi_ret(info):
    for log in reversed(info.get("logs", []) or []):
        b = base64.b64decode(log)
        if b[:4] == bytes.fromhex("151f7c75"):
            return b[4:]
    return None


def simulate_group(txns):
    if len(txns) > 1:
        for t in txns:
            t.group = None
        gid = txn.calculate_group_id(txns)
        for t in txns:
            t.group = gid
    stubs = [txn.SignedTransaction(t, b"") for t in txns]
    req = models.SimulateRequest(
        txn_groups=[models.SimulateRequestTransactionGroup(txns=stubs)],
        allow_empty_signatures=True,
        allow_unnamed_resources=True,
    )
    return algod_simulate(req)


def algod_simulate(req):
    # algod expects camelCase-ish? Use algosdk v2client by constructing a client
    client = __import__("algosdk.v2client.algod", fromlist=["AlgodClient"]).AlgodClient(
        ALGOD_TOKEN or "a" * 64, ALGOD_URL
    )
    return client.simulate_transactions(req)


def wait_confirm(txid, timeout=60):
    client = __import__("algosdk.v2client.algod", fromlist=["AlgodClient"]).AlgodClient(
        ALGOD_TOKEN or "a" * 64, ALGOD_URL
    )
    end = time.time() + timeout
    while time.time() < end:
        try:
            info = client.pending_transaction_info(txid)
        except Exception:
            info = {}
        if "confirmed-round" in info:
            return info
        if info.get("pool-error"):
            raise RuntimeError("pool error: " + str(info["pool-error"]))
        time.sleep(0.5)
    raise RuntimeError("timeout waiting for confirmation " + txid)


def send_group(txns, sender_sk, dry_run, label):
    if dry_run:
        sim = simulate_group(txns)
        groups = sim.get("txn-groups", [])
        if not groups:
            raise RuntimeError(f"{label}: simulation returned no groups")
        g = groups[0]
        if "failed-at" in g:
            raise RuntimeError(f"{label}: simulation FAILED: {g.get('failure-message')}")
        res = g.get("unnamed-resources-accessed", {})
        print(f"  [dry-run SIM OK] {label}: txns={len(txns)} boxes={len(res.get('boxes', []))} apps={res.get('apps', [])} accts={len(res.get('accounts', []))} assets={res.get('assets', [])}")
        return {"simulated": True, "sim": g}
    raw = b""
    for t in txns:
        raw += base64.b64decode(encoding.msgpack_encode(t.sign(sender_sk)))
    txid = http_json("/v2/transactions", method="POST", payload={"txn": base64.b64encode(raw).decode()} ) if False else None
    # send raw msgpack with correct content-type via urllib
    url = ALGOD_URL + "/v2/transactions"
    headers = {"Content-Type": "application/x-binary", "Accept": "application/json"}
    if ALGOD_TOKEN:
        headers["X-Algo-API-Token"] = ALGOD_TOKEN
    req = urllib.request.Request(url, data=raw, headers=headers, method="POST")
    with urllib.request.urlopen(req, timeout=30) as resp:
        txid = json.loads(resp.read())["txId"]
    info = wait_confirm(txid)
    rnd = info.get("confirmed-round")
    print(f"  [BROADCAST CONFIRMED] {label}: round={rnd} txid={txid}")
    return {"simulated": False, "txid": txid, "confirmed_round": rnd}


def prepare_group_with_resources(build_txns, sender_sk):
    """Build group, simulate without resources to discover unnamed resources, then
    prepend gas transactions carrying resource refs (same pattern as dossier PoC)."""
    # first simulation to discover resources (algod simulation allows unnamed resources)
    sim = simulate_group(build_txns())
    g = sim["txn-groups"][0]
    if "failed-at" in g:
        raise RuntimeError("pre-simulation failed: " + str(g.get("failure-message")))
    res = g.get("unnamed-resources-accessed", {})
    box_res = [(int(b["app"]), base64.b64decode(b["name"])) for b in res.get("boxes", [])]
    apps = [int(a) for a in res.get("apps", [])]
    accts = [a for a in res.get("accounts", []) if isinstance(a, str)]
    assets = [int(a) for a in res.get("assets", [])]
    extra_box_refs = int(res.get("extra-box-refs", 0) or 0)

    # Rebuild txns fresh (avoid mutated refs)
    new_txns = build_txns()
    main_idx = None
    for i, t in enumerate(new_txns):
        if isinstance(t, txn.ApplicationCallTxn):
            main_idx = i
            break
    if main_idx is None:
        return new_txns
    main_t = new_txns[main_idx]
    called = main_t.index
    sender = main_t.sender
    # strip resources from main txn
    main_t.boxes = None
    main_t.foreign_apps = None
    main_t.accounts = None
    main_t.foreign_assets = None
    norm_boxes = [(0 if (appid == 0 or appid == called) else appid, nm) for appid, nm in box_res]
    boxes_left = list(norm_boxes)
    extras_left = extra_box_refs
    apps_left = set(a for a in apps if a and a != called)
    accts_left = set(a for a in accts if a != sender)
    assets_left = set(assets)
    gas_txns = []
    sp = sp_obj(1000)
    while boxes_left or extras_left > 0 or apps_left or accts_left or assets_left:
        fa, bx, ac, ass = [], [], [], []
        progressed = False
        i = 0
        while i < len(boxes_left):
            appid, nm = boxes_left[i]
            need_fa = 0 if appid == 0 or appid in fa else 1
            if len(fa) + len(bx) + len(ac) + len(ass) + 1 + need_fa <= 8:
                if need_fa:
                    fa.append(appid)
                bx.append((appid, nm))
                boxes_left.pop(i)
                progressed = True
            else:
                i += 1
        while extras_left > 0 and len(fa) + len(bx) + len(ac) + len(ass) < 8:
            bx.append((0, b""))
            extras_left -= 1
            progressed = True
        for a in list(apps_left):
            if len(fa) + len(bx) + len(ac) + len(ass) < 8:
                if a not in fa:
                    fa.append(a)
                apps_left.discard(a)
                progressed = True
        for a in list(accts_left):
            if len(fa) + len(bx) + len(ac) + len(ass) < 8:
                ac.append(a)
                accts_left.discard(a)
                progressed = True
        for a in list(assets_left):
            if len(fa) + len(bx) + len(ac) + len(ass) < 8:
                ass.append(a)
                assets_left.discard(a)
                progressed = True
        if not progressed:
            raise RuntimeError("resource packing failed")
        bxrefs = [txn.BoxReference(0 if appid == 0 else fa.index(appid) + 1, nm) for appid, nm in bx]
        gas_txns.append(
            txn.ApplicationNoOpTxn(
                sender,
                sp_obj(1000),
                called,
                app_args=[sel("gas()void")],
                boxes=bxrefs or None,
                foreign_apps=fa or None,
                accounts=ac or None,
                foreign_assets=ass or None,
            )
        )
    return gas_txns + new_txns


def send_call_with_resources(build_txns, sender_sk, dry_run, label):
    txns = prepare_group_with_resources(build_txns, sender_sk)
    if len(txns) > 1:
        for t in txns:
            t.group = None
        gid = txn.calculate_group_id(txns)
        for t in txns:
            t.group = gid
    return send_group(txns, sender_sk, dry_run, label)


def stake_target(info, sender, sender_sk, dry_run, mbr_needed, fee_app=100000, fee_pay=1000):
    vid = info["validator_id"]
    pid = info["pool_app_id"]
    amount = info["min_entry_microalgo"] + (mbr_needed if mbr_needed else 0)
    sp = sp_obj()
    pay_sp = sp_obj(fee_pay)
    app_sp = sp_obj(fee_app)
    def build():
        p = txn.PaymentTxn(sender, pay_sp, logic.get_application_address(REGISTRY_APP_ID), amount)
        a = txn.ApplicationNoOpTxn(
            sender,
            app_sp,
            REGISTRY_APP_ID,
            app_args=[sel("addStake(pay,uint64,uint64)(uint64,uint64,uint64)"), abi_u64(vid), abi_u64(0)],
        )
        return [p, a]
    return send_call_with_resources(build, sender_sk, dry_run, f"stake validators {vid} (pool {pid}) amount={amount/1e6:.6f} ALGO")


def epoch_target(info, sender, sender_sk, dry_run, fee=100000):
    pid = info["pool_app_id"]
    sp = sp_obj(fee)
    def build():
        return [txn.ApplicationNoOpTxn(sender, sp, pid, app_args=[sel("epochBalanceUpdate()void")])]
    return send_call_with_resources(build, sender_sk, dry_run, f"epochBalanceUpdate pool {pid} (validator {info['validator_id']})")


def withdraw_target(info, sender, sender_sk, dry_run, fee=100000):
    pid = info["pool_app_id"]
    sp = sp_obj(fee)
    def build():
        return [txn.ApplicationNoOpTxn(sender, sp, pid, app_args=[sel("removeStake(address,uint64)void"), abi_addr(sender), abi_u64(0)])]
    return send_call_with_resources(build, sender_sk, dry_run, f"removeStake pool {pid} (validator {info['validator_id']})")


def optin_asa(asa_id, sender, sender_sk, dry_run):
    sp = sp_obj(1000)
    def build():
        return [txn.AssetTransferTxn(sender, sp, sender, 0, asa_id)]
    return send_call_with_resources(build, sender_sk, dry_run, f"opt-in ASA {asa_id}")


def main():
    ap = argparse.ArgumentParser(description="Reti residual reward guarded execution (Algorand mainnet)")
    ap.add_argument("--step", choices=["status", "stake", "epoch", "withdraw", "optin"], default="status")
    ap.add_argument("--targets", default=",".join(str(x) for x in DEFAULT_TARGETS), help="comma-separated validator ids")
    ap.add_argument("--asa", type=int, help="ASA id for --step optin")
    ap.add_argument("--broadcast", action="store_true", help="actually sign and broadcast (requires CONFIRM_BROADCAST env)")
    ap.add_argument("--dry-run", action="store_true", help="simulate only (default; never broadcasts)")
    args = ap.parse_args()

    if args.broadcast and args.dry_run:
        print("ABORT: --broadcast and --dry-run are mutually exclusive", file=sys.stderr)
        sys.exit(2)
    dry_run = not args.broadcast
    if args.broadcast:
        if os.environ.get("CONFIRM_BROADCAST", "") != "I_UNDERSTAND_ALGORAND_MAINNET":
            print("ABORT: --broadcast requires CONFIRM_BROADCAST=I_UNDERSTAND_ALGORAND_MAINNET", file=sys.stderr)
            sys.exit(2)
    elif os.environ.get("CONFIRM_BROADCAST", ""):
        print("NOTE: dry-run mode; CONFIRM_BROADCAST is set but --broadcast was not passed, no tx will be sent")

    target_ids = [int(x.strip()) for x in args.targets.split(",") if x.strip()]
    for vid in target_ids:
        if vid not in TARGETS:
            print(f"ABORT: target validator {vid} not in allowlist {sorted(TARGETS)}", file=sys.stderr)
            sys.exit(2)

    rnd, status = get_round()
    blk = check_chain_and_code(rnd)
    round_ts = int(blk.get("ts", int(time.time())))
    print(f"Algorand mainnet verified: round={rnd} ts={round_ts} gh={blk.get('gh')} registry_code=OK pool_template=OK")
    print(f"mode={'DRY-RUN (no broadcast)' if dry_run else 'BROADCAST'} step={args.step} targets={target_ids}")

    infos = []
    for vid in target_ids:
        try:
            info = inspect_target(vid, rnd, round_ts)
        except Exception as e:
            print(f"ABORT: failed inspecting validator {vid}: {e}", file=sys.stderr)
            sys.exit(2)
        infos.append(info)

    if args.step == "status":
        for info in infos:
            print(json.dumps({k: v for k, v in info.items() if k not in ("pool_global_state", "validator_pools")}, indent=1))
        bad = [i["validator_id"] for i in infos if not i["hard_ok"]]
        if bad:
            print(f"WARNING: hard preconditions failed for validators {bad}", file=sys.stderr)
            sys.exit(1)
        return

    sender, sender_sk = load_sender(require_signing=args.broadcast)
    print(f"sender={sender}")

    if args.step == "optin":
        if not args.asa:
            print("ABORT: --step optin requires --asa <asset id>", file=sys.stderr)
            sys.exit(2)
        if args.broadcast and sender_sk is None:
            raise RuntimeError("signing key required")
        try:
            optin_asa(args.asa, sender, sender_sk, dry_run)
        except Exception as e:
            print(f"FAILED optin: {e}", file=sys.stderr)
            sys.exit(1)
        return

    # hard precondition checks
    for info in infos:
        if not info["hard_ok"]:
            bad = {k: v for k, v in info["checks"].items() if not v}
            print(f"ABORT: validator {info['validator_id']} preconditions failed: {bad}", file=sys.stderr)
            sys.exit(1)
        if args.step in ("stake", "withdraw", "epoch") and info["reward_token_id"] != 0 and args.step == "withdraw":
            acct = get_account(sender, rnd)
            held = any(int(a.get("asset-id", 0)) == info["reward_token_id"] for a in acct.get("assets", []))
            if not held:
                print(
                    f"ABORT: validator {info['validator_id']} has reward token ASA {info['reward_token_id']}; "
                    f"sender is not opted in. Run: ./submit.sh optin --asa {info['reward_token_id']}",
                    file=sys.stderr,
                )
                sys.exit(2)

    if args.step == "stake":
        acct = get_account(sender, rnd)
        balance = int(acct.get("amount", 0))
        # MBR is only charged once per staker account across the protocol
        sps_box = get_box(REGISTRY_APP_ID, b"sps" + encoding.decode_address(sender), rnd)
        mbr_needed = 74100 if sps_box is None else 0
        # get exact addStakerMbr via app call? 74100 is current live getMbrAmounts; verify from registry box? keep constant with preflight print
        total_lock = sum(i["min_entry_microalgo"] for i in infos)
        total_pay = total_lock + mbr_needed
        # remaining fee estimate for safety check
        min_balance_req = int(acct.get("min-balance", 100000))
        if balance < total_pay + min_balance_req + 1_000_000:
            print(
                f"ABORT: sender balance {balance/1e6:.6f} ALGO insufficient; need >= {(total_pay+min_balance_req+1_000_000)/1e6:.6f} ALGO",
                file=sys.stderr,
            )
            sys.exit(2)
        print(f"stake plan: total principal={total_lock/1e6:.6f} ALGO, addStakerMbr={mbr_needed} microAlgo, sender_balance={balance/1e6:.6f} ALGO")
        for info in infos:
            existing = get_box(info["pool_app_id"], b"stakers", rnd)
            st = find_staker_in_box(existing, sender)
            if st is not None and st["balance"] > 0:
                print(f"SKIP stake validator {info['validator_id']}: sender already staked balance={st['balance']/1e6:.6f} ALGO")
                continue
            try:
                stake_target(info, sender, sender_sk, dry_run, mbr_needed)
                mbr_needed = 0  # only first staker add pays MBR
            except Exception as e:
                print(f"FAILED stake validator {info['validator_id']}: {e}", file=sys.stderr)
                sys.exit(1)
        return

    if args.step == "epoch":
        for info in infos:
            L = info["epoch_round_length"]
            stakers_box = get_box(info["pool_app_id"], b"stakers", rnd)
            st = find_staker_in_box(stakers_box, sender)
            if st is None or st["balance"] == 0:
                print(f"SKIP epoch validator {info['validator_id']}: sender has no stake in pool {info['pool_app_id']}")
                continue
            this_epoch_begin = rnd - (rnd % L)
            if st["entryRound"] >= this_epoch_begin:
                boundary = (st["entryRound"] // L + 1) * L
                print(
                    f"WAIT validator {info['validator_id']}: entryRound={st['entryRound']} not eligible this epoch; "
                    f"next eligible boundary round={boundary} (wait {boundary-rnd} rounds)"
                )
                continue
            # compute expected reward under contract formula
            pgs = info["pool_global_state"]
            algo_avail = info["pool_balance_microalgo"] - int(pgs.get("staked", 0)) - info["pool_min_balance_microalgo"]
            commission = algo_avail * info["percent_to_validator"] // 1_000_000
            remain = algo_avail - commission
            time_in = this_epoch_begin - st["entryRound"]
            time_pct = min(1000, (time_in * 1000) // L)
            # contract wideRatio([balance, origReward, timePct],[totalStaked,1000])
            expected = st["balance"] * remain * time_pct // (int(pgs.get("staked", 1)) * 1000)
            print(
                f"epoch plan validator {info['validator_id']} pool {info['pool_app_id']}: balance={st['balance']/1e6:.6f} ALGO "
                f"entryRound={st['entryRound']} epochBegin={this_epoch_begin} timePct={time_pct/10:.1f}% "
                f"algoAvail={algo_avail/1e6:.6f} commission={commission/1e6:.6f} expectedReward~={expected/1e6:.6f} ALGO"
            )
            try:
                epoch_target(info, sender, sender_sk, dry_run)
            except Exception as e:
                print(f"FAILED epoch validator {info['validator_id']}: {e}", file=sys.stderr)
                sys.exit(1)
        return

    if args.step == "withdraw":
        for info in infos:
            stakers_box = get_box(info["pool_app_id"], b"stakers", rnd)
            st = find_staker_in_box(stakers_box, sender)
            if st is None or st["balance"] == 0:
                print(f"SKIP withdraw validator {info['validator_id']}: sender has no stake")
                continue
            print(
                f"withdraw validator {info['validator_id']} pool {info['pool_app_id']}: balance={st['balance']/1e6:.6f} ALGO "
                f"totalRewarded={st['totalRewarded']/1e6:.6f} ALGO rewardTokenBalance={st['rewardTokenBalance']}"
            )
            try:
                withdraw_target(info, sender, sender_sk, dry_run)
            except Exception as e:
                print(f"FAILED withdraw validator {info['validator_id']}: {e}", file=sys.stderr)
                sys.exit(1)
        return


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        print(f"ERROR: {e}", file=sys.stderr)
        sys.exit(1)
