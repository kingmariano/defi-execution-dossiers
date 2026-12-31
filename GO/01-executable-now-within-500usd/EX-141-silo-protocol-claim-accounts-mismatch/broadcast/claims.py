#!/usr/bin/env python3
"""Silo Protocol (Algorand) guarded claim runner.

Default is DRY-RUN: only read-only algod reads + read-only transaction simulation.
Broadcast requires BOTH --broadcast AND CONFIRM_BROADCAST=YES, plus ALGORAND_PRIVATE_KEY
or ALGORAND_MNEMONIC in env. Optional --optin sends 0-amount ASA self-opt-in transfers
for missing USDC/DEFLY opt-ins (still requires broadcast confirmation).
Never writes keys to files or logs. No transaction is broadcast in dry-run.
"""
import argparse
import base64
import hashlib
import json
import os
import sys
import time

# dependencies are installed into /tmp by run.sh and exposed via PYTHONPATH
from algosdk import mnemonic, encoding
from algosdk.transaction import (
    LogicSigAccount, LogicSigTransaction, SignedTransaction,
    PaymentTxn, ApplicationNoOpTxn, AssetTransferTxn,
)
from algosdk.v2client import algod, models

USDC = 31566704
DEFLY = 470842789
FAMILY = {
    913906096: "call", 913908430: "put", 913936455: "put", 913938637: "put",
    913943633: "put", 913946536: "put", 913948127: "put", 913951447: "put",
    956194308: "call", 956247502: "call", 956247713: "call", 956266005: "call",
    956274842: "call", 956281863: "call", 956282323: "put",
}
CODE_SHA256 = {
    913906096: "104946c26689c2ee7977808f492afedcd25ee3807a3653eb620b92bddfa740f7",
    913951447: "34b9e5ff1923ef1d902566cfbcc8505a8d469cf6dfc679ee5eb98dc591a6af8f",
    956281863: "9eafb1e92a6028594ff0ec1e082c9df44af481926e946d796a34a9895231db10",
    956282323: "691bf2ccd0220b568b1a5c7a2cc5ca0a8ef45ec237ee8c1328162ffa78617f61",
}
DEFAULT_SIM_SENDER = "4CWGVKYS2HYGMLVPAYZBVQXBPDAFPHKW6V5JOY3LF3KZVY3CIFHOJCSGWE"
FEE_PER_TXN = 1000  # microALGO; 4 txns/group = 4000 microALGO


def b64_to_int(v):
    if v.get("type") == 2:
        return int(v.get("uint", 0))
    b = base64.b64decode(v.get("bytes", ""))
    return int.from_bytes(b, "big") if b else 0


def addr_str(b32):
    chk = hashlib.new("sha512_256", b32).digest()[-4:]
    return base64.b32encode(b32 + chk).decode().rstrip("=")


def read_live(client, address):
    for i in range(4):
        try:
            return client.account_info(address)
        except Exception as e:
            if i == 3:
                raise
            time.sleep(1.5)


def local_map(acct, app_id):
    for ls in acct.get("apps-local-state", []) or []:
        if ls.get("id") == app_id:
            return {base64.b64decode(x["key"]): x["value"] for x in (ls.get("key-value") or [])}
    return None


def compute_claim(app, family, W, victim_acct, W_acct):
    wloc = local_map(W_acct, app)
    if not wloc or b"collateral" not in wloc or b"exercised" not in wloc or b"strike_figure" not in wloc:
        return None, "vault config missing"
    cfg = {k.decode(): b64_to_int(v) for k, v in wloc.items() if len(k) != 32}
    vloc = local_map(victim_acct, app)
    if not vloc:
        return None, "victim not opted in"
    w_raw = encoding.decode_address(W)
    if w_raw not in vloc:
        return None, "victim local claim already absent/claimed"
    holdings = b64_to_int(vloc[w_raw])
    if holdings <= 0:
        return None, "zero holdings"
    collateral = cfg["collateral"]
    exercised = cfg["exercised"]
    dec = 10 ** cfg["decimals"]
    asset_id = cfg.get("asset_id", 0)
    if family == "call":
        underlying = (collateral - exercised) * holdings // collateral
        usdc = 1003 * cfg["strike_figure"] * (10 ** cfg["strike_magnitude"]) * exercised * holdings // (1000 * dec * collateral)
    else:
        usdc = (collateral - exercised) * cfg["strike_figure"] * (10 ** cfg["strike_magnitude"]) * holdings // (collateral * dec)
        underlying = 1003 * exercised * holdings // (1000 * collateral)
    return {
        "app": app, "family": family, "vault": W, "victim": victim_acct["address"],
        "holdings": holdings, "payout_underlying": underlying, "payout_usdc": usdc,
        "asset_id": asset_id, "w_algo": int(W_acct.get("amount", 0)),
        "w_min_balance": int(W_acct.get("min-balance", 0) or 0),
        "w_assets": {int(x["asset-id"]): int(x["amount"]) for x in W_acct.get("assets", []) or []},
    }, None


def build_group(sp, attacker, p, lsig_prog):
    app = p["app"]; W = p["vault"]; victim = p["victim"]; fam = p["family"]
    asset_id = p["asset_id"]
    lsig = LogicSigAccount(base64.b64decode(lsig_prog))
    t0 = PaymentTxn(attacker, sp, W, 3000)
    t1 = ApplicationNoOpTxn(W, sp, app, app_args=[b"claim"], accounts=[victim])
    if fam == "call":
        if asset_id != 0:
            t2 = AssetTransferTxn(W, sp, attacker, p["payout_underlying"], asset_id)
        else:
            t2 = PaymentTxn(W, sp, attacker, p["payout_underlying"])
        t3 = AssetTransferTxn(W, sp, attacker, p["payout_usdc"], USDC)
    else:
        t2 = AssetTransferTxn(W, sp, attacker, p["payout_usdc"], USDC)
        if asset_id != 0:
            t3 = AssetTransferTxn(W, sp, attacker, p["payout_underlying"], asset_id)
        else:
            t3 = PaymentTxn(W, sp, attacker, p["payout_underlying"])
    txns = [t0, t1, t2, t3]
    from algosdk.transaction import assign_group_id
    assign_group_id(txns)
    return txns, lsig


def make_signed(txns, lsig, sk=None, allow_empty=False):
    if allow_empty:
        return [SignedTransaction(txns[0], b"")] + [LogicSigTransaction(t, lsig) for t in txns[1:]]
    t0 = txns[0].sign(sk)
    return [t0] + [LogicSigTransaction(t, lsig) for t in txns[1:]]


def simulate_group(client, signed):
    req = models.SimulateRequest(
        txn_groups=[models.SimulateRequestTransactionGroup(txns=signed)],
        allow_empty_signatures=True,
    )
    res = client.simulate_transactions(req)
    g = res.get("txn-groups", [{}])[0]
    return res, g.get("failure-message")


def wait_confirm(client, txid, timeout=30):
    for _ in range(timeout * 2):
        try:
            info = client.pending_transaction_info(txid)
            if info.get("confirmed-round"):
                return info
        except Exception:
            pass
        time.sleep(0.5)
    raise RuntimeError(f"transaction {txid} not confirmed within {timeout}s")


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser()
    ap.add_argument("--broadcast", action="store_true")
    ap.add_argument("--optin", action="store_true")
    ap.add_argument("--max-claims", type=int, default=0, help="limit claims (0=all live claims)")
    ap.add_argument("--simulate-all", action="store_true")
    args = ap.parse_args()

    if args.broadcast and os.environ.get("CONFIRM_BROADCAST") != "YES":
        raise SystemExit("Refusing broadcast: set CONFIRM_BROADCAST=YES explicitly")
    dry_run = not args.broadcast
    algod_url = os.environ.get("ALGOD_URL")
    if not algod_url:
        raise SystemExit("ALGOD_URL env var is required (e.g., your algod/AlgoNode endpoint; keep tokens in env only)")
    client = algod.AlgodClient(os.environ.get("ALGOD_TOKEN", ""), algod_url, headers={"User-Agent": "silo-claim-check"})
    lsigs = json.load(open(os.path.join(here, "vault_lsigs.json")))
    plan = json.load(open(os.path.join(here, "claims_plan.json")))

    # derive attacker key/address if provided
    sk = None
    attacker = os.environ.get("ALGORAND_SENDER", "").strip() or None
    pk_b64 = os.environ.get("ALGORAND_PRIVATE_KEY", "").strip()
    mn = os.environ.get("ALGORAND_MNEMONIC", "").strip()
    if pk_b64:
        sk = base64.b64decode(pk_b64)
        if len(sk) != 64:
            raise SystemExit("ALGORAND_PRIVATE_KEY must be base64 64-byte Algorand private key")
        from algosdk.account import address_from_private_key
        attacker = address_from_private_key(sk)
    elif mn:
        sk = mnemonic.to_private_key(mn)
        from algosdk.account import address_from_private_key
        attacker = address_from_private_key(sk)
    if args.broadcast and sk is None:
        raise SystemExit("Broadcast requires ALGORAND_PRIVATE_KEY or ALGORAND_MNEMONIC in env")
    sim_sender = attacker or DEFAULT_SIM_SENDER

    # verify lsig programs match vault addresses
    for W, rec in lsigs.items():
        if LogicSigAccount(base64.b64decode(rec["program_b64"])).address() != W:
            raise SystemExit(f"LogicSig program does not match vault {W}")
    # verify family mapping and deployed approval-program hashes unchanged
    for app_id, expected_sha in CODE_SHA256.items():
        for attempt in range(4):
            try:
                ap = client.application_info(app_id)
                break
            except Exception:
                if attempt == 3:
                    raise
                time.sleep(1.5)
        prog = base64.b64decode(ap["params"]["approval-program"])
        got = hashlib.sha256(prog).hexdigest()
        if got != expected_sha:
            raise SystemExit(f"ABORT: app {app_id} approval program hash changed: {got} != {expected_sha}")
    status = client.status()
    last_round = status.get("last-round")

    # live-read unique vaults and victims
    vaults = sorted(set(x["vault"] for x in plan))
    victims = sorted(set(x["victim"] for x in plan))
    vault_accts = {W: read_live(client, W) for W in vaults}
    victim_accts = {v: read_live(client, v) for v in victims}

    claims = []
    skipped = []
    for p in plan:
        app = int(p["app"])
        if app not in FAMILY:
            raise SystemExit(f"Unknown app {app}")
        rec, reason = compute_claim(app, FAMILY[app], p["vault"], victim_accts[p["victim"]], vault_accts[p["vault"]])
        if rec is None:
            skipped.append({"app": app, "vault": p["vault"], "victim": p["victim"], "reason": reason})
        else:
            claims.append(rec)
    if args.max_claims:
        claims = claims[:args.max_claims]

    # per-vault liquidity / minimum-balance checks
    by_vault = {}
    for c in claims:
        by_vault.setdefault(c["vault"], []).append(c)
    liquidity_errors = []
    for W, cs in by_vault.items():
        wa = vault_accts[W]
        sum_algo = sum(c["payout_underlying"] for c in cs if c["asset_id"] == 0)
        sum_usdc = sum(c["payout_usdc"] for c in cs)
        sum_defly = sum(c["payout_underlying"] for c in cs if c["asset_id"] == DEFLY)
        other = [c for c in cs if c["asset_id"] not in (0, DEFLY)]
        if other:
            liquidity_errors.append(f"{W}: unsupported asset_id in claims")
        if sum_algo > int(wa.get("amount", 0)) - int(wa.get("min-balance", 0) or 0):
            liquidity_errors.append(f"{W}: ALGO payout {sum_algo} exceeds balance-minus-MBR")
        if sum_usdc > int(cs[0]["w_assets"].get(USDC, 0)):
            liquidity_errors.append(f"{W}: USDC payout {sum_usdc} exceeds W USDC balance")
        if sum_defly > int(cs[0]["w_assets"].get(DEFLY, 0)):
            liquidity_errors.append(f"{W}: DEFLY payout {sum_defly} exceeds W DEFLY balance")

    total_algo = sum(c["payout_underlying"] for c in claims if c["asset_id"] == 0)
    total_usdc = sum(c["payout_usdc"] for c in claims)
    total_defly = sum(c["payout_underlying"] for c in claims if c["asset_id"] == DEFLY)
    fees_micro = len(claims) * 4 * FEE_PER_TXN
    required_asas = sorted(set([USDC] + ([DEFLY] if any(c["asset_id"] == DEFLY for c in claims) else [])))

    # attacker balance / opt-in preflight
    attacker_check = None
    if attacker:
        aa = read_live(client, attacker)
        held = {int(x["asset-id"]): int(x["amount"]) for x in aa.get("assets", []) or []}
        missing = [a for a in required_asas if a not in held]
        attacker_check = {
            "address": attacker, "algo": int(aa.get("amount", 0)), "min_balance": int(aa.get("min-balance", 0) or 0),
            "assets": held, "required_optins": required_asas, "missing_optins": missing,
            "fees_microalgo": fees_micro,
            "enough_algo": int(aa.get("amount", 0)) >= int(aa.get("min-balance", 0) or 0) + fees_micro + (100000 * len(missing)),
        }

    summary = {
        "mode": "DRY_RUN" if dry_run else "BROADCAST",
        "algod_last_round": last_round,
        "plan_pairs": len(plan), "live_claims": len(claims), "skipped": skipped,
        "totals": {"algo_micro": total_algo, "usdc_micro": total_usdc, "defly_micro": total_defly,
                   "algo": total_algo / 1e6, "usdc": total_usdc / 1e6, "defly": total_defly / 1e6,
                   "fees_algo": fees_micro / 1e6},
        "liquidity_errors": liquidity_errors,
        "attacker": attacker_check,
        "required_optins": required_asas,
        "claims": claims,
    }
    print(json.dumps(summary, indent=1))

    if liquidity_errors:
        raise SystemExit("ABORT: liquidity/min-balance check failed")
    if attacker_check and attacker_check["missing_optins"] and args.broadcast and not args.optin:
        raise SystemExit(f"ABORT: attacker missing ASA opt-ins {attacker_check['missing_optins']}; rerun with --optin or opt in via wallet")
    if attacker_check and not attacker_check["enough_algo"]:
        raise SystemExit("ABORT: attacker ALGO balance below min_balance+fees(+optin MBR)")

    if dry_run:
        # simulate up to two representative non-DEFLY groups using empty signatures (no key/sign/broadcast)
        sim_pairs = []
        for fam in ("call", "put"):
            for c in claims:
                if c["family"] == fam and c["asset_id"] == 0:
                    sim_pairs.append(c); break
        if args.simulate_all:
            sim_pairs = [c for c in claims if c["asset_id"] == 0]
        sp = client.suggested_params()
        sp.fee = FEE_PER_TXN; sp.flat_fee = True
        sim_results = []
        for c in sim_pairs:
            txns, lsig = build_group(sp, sim_sender, c, lsigs[c["vault"]]["program_b64"])
            signed = make_signed(txns, lsig, allow_empty=True)
            res, failure = simulate_group(client, signed)
            sim_results.append({"app": c["app"], "vault": c["vault"], "victim": c["victim"], "failure": failure,
                                "last_round": res.get("last-round")})
            print(f"SIM app={c['app']} {c['family']} vault={c['vault'][:8]} failure={failure}")
        failed = [s for s in sim_results if s["failure"]]
        print(json.dumps({"simulations": sim_results}, indent=1))
        if failed:
            raise SystemExit("ABORT: dry-run simulation failed")
        print("\n[DRY-RUN OK] Preflight+simulation passed; no transaction signed or sent.")
        return

    # ---- guarded broadcast path ----
    def send_and_wait(signed_txns, label):
        try:
            txid = client.send_transactions(signed_txns)
        except Exception as e:
            txid2 = signed_txns[0].get_txid() if hasattr(signed_txns[0], "get_txid") else None
            raise RuntimeError(f"{label} send failed: {e}")
        wait_confirm(client, txid, timeout=40)
        return txid

    # optional ASA opt-ins first
    if args.optin and attacker_check and attacker_check["missing_optins"]:
        sp = client.suggested_params(); sp.fee = FEE_PER_TXN; sp.flat_fee = True
        for asa in attacker_check["missing_optins"]:
            t = AssetTransferTxn(attacker, sp, attacker, 0, asa)
            stx = t.sign(sk)
            txid = send_and_wait([stx], f"optin {asa}")
            print(f"OPTIN asset {asa} confirmed {txid}")
        for asa in list(attacker_check["missing_optins"]):
            pass
        # re-check attacker account
        aa = read_live(client, attacker)
        held = {int(x["asset-id"]): int(x["amount"]) for x in aa.get("assets", []) or []}
        still = [a for a in required_asas if a not in held]
        if still:
            raise SystemExit(f"ABORT: still missing opt-ins after optin step: {still}")

    for i, c in enumerate(claims):
        # fresh suggested params per group (flat fee 1000/txn)
        sp = client.suggested_params()
        sp.fee = FEE_PER_TXN; sp.flat_fee = True
        # fresh victim state check to avoid wasting an obviously invalid group
        va = read_live(client, c["victim"])
        live_rec, reason = compute_claim(c["app"], c["family"], c["vault"], va, vault_accts[c["vault"]])
        if live_rec is None:
            print(f"SKIP app={c['app']} vault={c['vault'][:8]} victim={c['victim'][:8]}: {reason}")
            continue
        txns, lsig = build_group(sp, attacker, live_rec, lsigs[c["vault"]]["program_b64"])
        signed = make_signed(txns, lsig, sk=sk, allow_empty=False)
        try:
            txid = send_and_wait(signed, f"claim {i+1}/{len(claims)}")
            print(f"CLAIM {i+1}/{len(claims)} app={c['app']} {c['family']} vault={c['vault'][:8]} victim={c['victim'][:8]} "
                  f"algo={live_rec['payout_underlying']} usdc={live_rec['payout_usdc']} asset_id={live_rec['asset_id']} txid={txid}")
        except Exception as e:
            print(f"ERROR claim {i+1}: {e}; continuing with remaining claims")
    print("BROADCAST_COMPLETE: claimed live pairs; verify balances and claim local state deletion in explorer")


if __name__ == "__main__":
    main()
