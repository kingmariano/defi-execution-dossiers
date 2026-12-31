#!/usr/bin/env python3
"""EX-46 guarded chain-native executor for Token Mill Solana V1 pending-staking-fee capture.

Default is read-only dry-run simulation. No transaction is sent unless BOTH:
  --broadcast  AND  CONFIRM_BROADCAST=YES  AND a signing key is provided via env.

Env var names (never put secrets in files):
  SOLANA_RPC_URL         Solana RPC endpoint (optional; defaults to public endpoints)
  SOLANA_KEYPAIR_PATH    path to Solana CLI keypair JSON for signing/broadcast
  SOLANA_PRIVATE_KEY     base58 secret key alternative for signing/broadcast
  SOLANA_USER_PUBKEY     read-only user pubkey for dry-run when no key is provided
  CONFIRM_BROADCAST      must equal YES for --broadcast

Examples:
  SOLANA_USER_PUBKEY=2xWN8DxHoeNBzT7XCNnPtdvNFSpARkkqbwsCgmRchiBG \
    python3 token_mill_execute.py --dry-run --market 9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM
  SOLANA_KEYPAIR_PATH=~/.config/solana/id.json CONFIRM_BROADCAST=YES \
    python3 token_mill_execute.py --broadcast --market 9MG...
"""
import argparse
import base64
import hashlib
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import token_mill_lib as tm  # noqa: E402
from solders.hash import Hash  # noqa: E402
from solders.keypair import Keypair  # noqa: E402
from solders.message import Message  # noqa: E402
from solders.transaction import Transaction  # noqa: E402

DEFAULT_MARKET = "9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM"


def load_keypair():
    """Load signing keypair from env if provided; returns None for read-only dry-run."""
    path = os.environ.get("SOLANA_KEYPAIR_PATH")
    if path:
        with open(os.path.expanduser(path), "r", encoding="utf-8") as f:
            return Keypair.from_json(f.read())
    secret = os.environ.get("SOLANA_PRIVATE_KEY")
    if secret:
        return Keypair.from_base58_string(secret)
    return None


def check_program_hash():
    res = tm.rpc("getAccountInfo", [tm.V1_PROGRAMDATA, {"encoding": "base64"}])
    val = res.get("result", {}).get("value")
    if val is None:
        return {"ok": False, "error": "ProgramData account not found"}
    raw = base64.b64decode(val["data"][0])
    # ProgramData: 4-byte tag + 8-byte slot + 1-byte authority option + 32-byte authority + ELF
    elf = raw[45:]
    digest = hashlib.sha256(elf).hexdigest()
    return {
        "ok": digest == tm.V1_ELF_SHA256,
        "elf_sha256": digest,
        "expected": tm.V1_ELF_SHA256,
        "elf_bytes": len(elf),
        "upgrade_slot": int.from_bytes(raw[4:12], "little"),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", help="read-only simulation (default)")
    ap.add_argument("--broadcast", action="store_true", help="sign and send (requires CONFIRM_BROADCAST=YES and key)")
    ap.add_argument("--market", default=DEFAULT_MARKET)
    ap.add_argument("--wrap-lamports", type=int, default=1_000_000)
    ap.add_argument("--buy-lamports", type=int, default=1)
    ap.add_argument("--min-net-lamports", type=int, default=1_000)
    ap.add_argument("--compute-unit-limit", type=int, default=400_000)
    ap.add_argument("--priority-fee-micro-lamports", type=int, default=int(os.environ.get("PRIORITY_FEE_MICROLAMPORTS", "0")))
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    if args.broadcast and args.dry_run:
        raise SystemExit("ABORT: choose --dry-run or --broadcast, not both")
    do_broadcast = args.broadcast
    keypair = load_keypair()
    if do_broadcast:
        if os.environ.get("CONFIRM_BROADCAST") != "YES":
            raise SystemExit("ABORT: --broadcast requires CONFIRM_BROADCAST=YES in env")
        if keypair is None:
            raise SystemExit("ABORT: --broadcast requires SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY in env")
        user = keypair.pubkey()
    else:
        if keypair is not None:
            user = keypair.pubkey()
        else:
            pub = os.environ.get("SOLANA_USER_PUBKEY")
            if not pub:
                raise SystemExit("ABORT: dry-run needs SOLANA_USER_PUBKEY (or a signing key in env)")
            user = tm.pk(pub)

    # --- Preflight reads ---
    chain_slot = tm.rpc("getSlot", [])["result"]
    epoch = tm.rpc("getEpochInfo", [])["result"]
    hash_check = check_program_hash()
    if not hash_check["ok"]:
        raise SystemExit(f"ABORT: Token Mill V1 ProgramData ELF hash mismatch: {hash_check}")

    market_res = tm.rpc("getAccountInfo", [args.market, {"encoding": "base64"}])["result"]["value"]
    if market_res is None:
        raise SystemExit("ABORT: market account not found")
    if market_res["owner"] != str(tm.V1_PROG):
        raise SystemExit(f"ABORT: market owner is {market_res['owner']}, expected {tm.V1_PROG}")
    md = tm.decode_market(market_res["data"][0])
    if md["quote_mint"] != tm.WSOL:
        raise SystemExit(f"ABORT: market quote mint is {md['quote_mint']}, not WSOL")
    if md["pending_staking_fees"] <= 0:
        raise SystemExit("ABORT: market pending_staking_fees is zero (already claimed or no fees)")

    staking_acc = tm.pda([b"market_staking", bytes(tm.pk(args.market))], tm.V1_PROG)
    sx = tm.rpc("getAccountInfo", [str(staking_acc), {"encoding": "base64"}])["result"]["value"]
    staking_state = tm.decode_staking(sx["data"][0]) if sx is not None else None
    if staking_state is not None:
        if not (
            staking_state["amount_staked"] == 0
            and staking_state["total_amount_vested"] == 0
            and staking_state["acc_reward_amount_per_share"] == 0
        ):
            raise SystemExit(
                "ABORT: MarketStaking accumulator is not fresh "
                f"(amount_staked={staking_state['amount_staked']}, vested={staking_state['total_amount_vested']}, "
                f"acc={staking_state['acc_reward_amount_per_share']}); first-staker capture would yield 0"
            )

    # User balance / rent preflight
    lamports = tm.rpc("getBalance", [str(user)])["result"]["value"]
    rents = tm.fetch_rents()
    base_mint = md["base_mint"]
    mint_info = tm.rpc("getAccountInfo", [str(base_mint), {"encoding": "base64"}])["result"]["value"]
    if mint_info is None:
        raise SystemExit("ABORT: base mint account not found")
    base_prog = tm.pk(mint_info["owner"])
    base_ata = tm.ata(user, base_mint, base_prog)
    wsol_ata = tm.ata(user, tm.WSOL, tm.TOKEN_PROG)
    ata_missing = 0
    for a in (base_ata, wsol_ata):
        if tm.rpc("getAccountInfo", [str(a), {"encoding": "base64"}])["result"]["value"] is None:
            ata_missing += 1
    locked_rent = rents["position_112"] + (0 if sx is not None else rents["staking_72"])
    priority_fee = (args.compute_unit_limit * args.priority_fee_micro_lamports + 999_999) // 1_000_000
    required_temporary = args.wrap_lamports + locked_rent + tm.TX_BASE_FEE_DEFAULT + priority_fee + ata_missing * rents["ata_165"]
    preflight = {
        "slot": chain_slot,
        "epoch": epoch,
        "program_hash": hash_check,
        "market": args.market,
        "base_mint": str(base_mint),
        "base_token_program": str(base_prog),
        "quote_mint": str(tm.WSOL),
        "pending_staking_fees_lamports": md["pending_staking_fees"],
        "market_quote_balance_lamports": md["pending_staking_fees"],  # replaced below
        "staking_account_exists": sx is not None,
        "staking_state": staking_state,
        "user": str(user),
        "user_lamports": lamports,
        "rents_live": rents,
        "ata_missing_count": ata_missing,
        "required_temporary_lamports": required_temporary,
        "priority_fee_lamports": priority_fee,
        "compute_unit_limit": args.compute_unit_limit,
    }
    mq = tm.ata(tm.pk(args.market), tm.WSOL, tm.TOKEN_PROG)
    qbal = tm.rpc("getTokenAccountBalance", [str(mq)])["result"]["value"]
    preflight["market_quote_balance_lamports"] = int(qbal["amount"])
    if lamports < required_temporary:
        raise SystemExit(
            f"ABORT: insufficient SOL for temporary capital/rents: have {lamports}, need {required_temporary} lamports"
        )

    # --- Build + simulate full capture path (read-only) ---
    prep = tm.prepare_capture(
        args.market,
        user,
        wrap=args.wrap_lamports,
        buy_amt=args.buy_lamports,
        extra_claim=False,
        compute_unit_limit=args.compute_unit_limit,
        compute_unit_price=args.priority_fee_micro_lamports,
    )
    if "error" in prep:
        raise SystemExit(f"ABORT: {prep}")
    if prep["simulation_err"] is not None:
        raise SystemExit(f"ABORT: simulation failed: {prep['simulation_err']} logs={prep['logs_tail']}")
    net = prep["net_lamports_after_unrecoverable_rent_and_fee"]
    if net is None or net < args.min_net_lamports:
        raise SystemExit(
            f"ABORT: net {net} lamports below min_net_lamports={args.min_net_lamports} "
            f"(gross={prep['gross_lamports_before_rent_and_fee']}, locked_rent={prep['locked_rent_lamports']})"
        )

    out = {
        "mode": "broadcast" if do_broadcast else "dry-run",
        "preflight": preflight,
        "simulation": tm.strip_private(prep),
        "unsigned_message_base64": prep["_message_base64"],
    }

    if not do_broadcast:
        out["note"] = "Read-only simulateTransaction result. No transaction signed or sent."
        print(json.dumps(out, indent=2))
        if args.out:
            with open(args.out, "w", encoding="utf-8") as f:
                json.dump(out, f, indent=2)
        return

    # --- Broadcast path (only with explicit confirmation + key) ---
    bh = tm.rpc("getLatestBlockhash", [{"commitment": "confirmed"}])["result"]["value"]["blockhash"]
    msg = Message.new_with_blockhash(prep["_ixs"], user, Hash.from_string(bh))
    tx = Transaction.new_unsigned(msg)
    tx.sign([keypair], tx.message.recent_blockhash)
    encoded = base64.b64encode(bytes(tx)).decode()
    sim_res = tm.rpc("simulateTransaction", [encoded, {"sigVerify": True, "encoding": "base64"}])
    sim_val = sim_res.get("result", {}).get("value", {})
    if sim_val.get("err") is not None:
        raise SystemExit(f"ABORT: signed simulation failed: {sim_val.get('err')}")
    send_res = tm.rpc("sendTransaction", [encoded, {"encoding": "base64", "skipPreflight": False, "maxRetries": 3}])
    if "error" in send_res or "result" not in send_res:
        raise SystemExit(f"ABORT: sendTransaction failed: {send_res}")
    sig = send_res["result"]
    out["signature"] = sig
    out["explorer"] = f"https://solscan.io/tx/{sig}"
    status = None
    for _ in range(30):
        time.sleep(2)
        st = tm.rpc("getSignatureStatuses", [[sig], {"searchTransactionHistory": True}])
        vals = st.get("result", {}).get("value") or []
        if vals and vals[0] is not None:
            status = vals[0]
            if status.get("err") is not None or status.get("confirmationStatus") in ("confirmed", "finalized"):
                break
    out["confirmation_status"] = status
    print(json.dumps(out, indent=2))
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=2)


if __name__ == "__main__":
    main()
