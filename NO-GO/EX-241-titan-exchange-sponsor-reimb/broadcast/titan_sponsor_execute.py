#!/usr/bin/env python3
"""EX-241 Titan Exchange SponsorTipPayment over-credit executor (Solana mainnet-beta).

NO-GO: max realistic net is 0.00062 SOL (~$0.037) on the single quota-128 deployer tracker,
and typical quota-25 tracker yields 0.00012 SOL (~$0.007); fresh wallets have no tracker and
SponsorshipTracker creation/recharge requires sponsor authority signature.

Default is read-only DRY-RUN simulation (simulateTransaction). No transaction is signed or
sent unless BOTH --broadcast AND CONFIRM_BROADCAST=YES AND a keypair is provided via env.
Never logs key material or stores secrets.
"""
import argparse
import base64
import hashlib
import json
import os
import sys
import time
import urllib.request

from solders.pubkey import Pubkey
from solders.instruction import Instruction, AccountMeta
from solders.message import Message
from solders.hash import Hash
from solders.keypair import Keypair
from solders.transaction import Transaction

MAINNET_GENESIS = "5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d"
SPONSOR = Pubkey.from_string("sponsorKDrY6B1TXJQ5GKUdvGNSbSKRsW8UxGp82Q5Q")
VAULT = Pubkey.from_string("HSNvdhAEvXtNfMjE5h6qyVSQmqQ1weEhg8LFi8Z11vMn")
PROGRAMDATA = "F4MwDEvy1zHnedFeDDDfQ6wcrAWf5WqYGTeM9iQzdHWB"
EXPECTED_UPGRADE_AUTHORITY = "H92mY1R6CYDPpHjisrE3C7xqfgp7751f2R13aRoT4SbB"
EXPECTED_ELF_SHA256 = "c64da9a3edf8ce073e33cb707a6fcab3e436a92dc3b550c55998c2a21f6871a5"
EXPECTED_ELF_LEN = 56616
SYSVAR_IX = Pubkey.from_string("Sysvar1nstructions1111111111111111111111111")
SYSTEM = Pubkey.from_string("11111111111111111111111111111111")
COMPUTE_BUDGET = Pubkey.from_string("ComputeBudget111111111111111111111111111111")
DEFAULT_TIP = Pubkey.from_string("TJzUUoKA3ngRDkgf6g42r2tv4uUNnf2S2mngawi61fi")
SOL_USD_DEFAULT = 59.4


def rpc_url():
    url = os.environ.get("SOLANA_RPC_URL")
    if not url:
        raise SystemExit("ABORT: SOLANA_RPC_URL env var required (Solana mainnet-beta; never embed keys in files)")
    return url


def rpc(method, params, retries=5):
    url = rpc_url()
    last = None
    for _ in range(retries):
        try:
            req = urllib.request.Request(
                url,
                data=json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode(),
                headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"},
            )
            res = json.load(urllib.request.urlopen(req, timeout=60))
            if "error" in res:
                raise RuntimeError(str(res["error"]))
            return res["result"]
        except Exception as e:  # noqa: BLE001
            last = e
            time.sleep(1.0)
    raise RuntimeError(f"RPC {method} failed: {last}")


def load_keypair():
    path = os.environ.get("SOLANA_KEYPAIR_PATH")
    if path:
        with open(os.path.expanduser(path), "r", encoding="utf-8") as f:
            return Keypair.from_json(f.read())
    secret = os.environ.get("SOLANA_PRIVATE_KEY")
    if secret:
        return Keypair.from_base58_string(secret)
    return None


def b58_pubkey(raw):
    return str(Pubkey.from_bytes(raw))


def check_preflight():
    gen = rpc("getGenesisHash", [])
    if gen != MAINNET_GENESIS:
        raise SystemExit(f"ABORT: RPC genesis {gen} is not Solana mainnet-beta ({MAINNET_GENESIS})")
    pd = rpc("getAccountInfo", [PROGRAMDATA, {"encoding": "base64", "commitment": "finalized"}])["value"]
    if pd is None:
        raise SystemExit("ABORT: sponsor ProgramData account missing")
    raw = base64.b64decode(pd["data"][0])
    elf = raw[45:]
    digest = hashlib.sha256(elf).hexdigest()
    authority = b58_pubkey(raw[13:45]) if raw[12] else None
    if digest != EXPECTED_ELF_SHA256 or len(elf) != EXPECTED_ELF_LEN:
        raise SystemExit(f"ABORT: sponsor ELF changed (len={len(elf)} sha256={digest})")
    if authority != EXPECTED_UPGRADE_AUTHORITY:
        raise SystemExit(f"ABORT: unexpected sponsor upgrade authority {authority}")
    vault = rpc("getAccountInfo", [str(VAULT), {"encoding": "base64", "commitment": "finalized"}])["value"]
    if vault is None or vault["owner"] != str(SPONSOR):
        raise SystemExit("ABORT: sponsor vault missing or wrong owner")
    vraw = base64.b64decode(vault["data"][0])
    if vraw != bytes.fromhex("00fe"):
        raise SystemExit(f"ABORT: vault discriminator changed: {vraw.hex()}")
    if vault["lamports"] <= 0:
        raise SystemExit("ABORT: sponsor vault empty")
    slot = rpc("getSlot", [{"commitment": "finalized"}])
    return {
        "slot": slot,
        "programdata": PROGRAMDATA,
        "elf_sha256": digest,
        "elf_len": len(elf),
        "upgrade_authority": authority,
        "vault": str(VAULT),
        "vault_lamports": vault["lamports"],
    }


def check_tracker(user):
    tracker, bump = Pubkey.find_program_address([b"sponsorship_tracker", bytes(user)], SPONSOR)
    acc = rpc("getAccountInfo", [str(tracker), {"encoding": "base64", "commitment": "finalized"}])["value"]
    if acc is None:
        raise SystemExit(
            "ABORT: no SponsorshipTracker PDA for this wallet; fresh wallets cannot create/recharge "
            "a tracker (InitializeSponsorshipTracker/ModifySponsorTracker require sponsor authority)"
        )
    if acc["owner"] != str(SPONSOR):
        raise SystemExit("ABORT: tracker PDA owner mismatch")
    raw = base64.b64decode(acc["data"][0])
    if len(raw) != 36:
        raise SystemExit(f"ABORT: tracker data length {len(raw)} != 36")
    quota = int.from_bytes(raw[32:34], "little")
    if quota <= 1:
        raise SystemExit(f"ABORT: tracker quota {quota} (need >1 for positive net; quota=1 nets 0)")
    return tracker, bump, quota


def build_ixs(user, tracker, pairs, priority_fee_microlamports, tip=DEFAULT_TIP):
    ixs = []
    if priority_fee_microlamports > 0:
        ixs.append(Instruction(COMPUTE_BUDGET, bytes([2]) + (400_000).to_bytes(4, "little"), []))
        ixs.append(Instruction(COMPUTE_BUDGET, bytes([3]) + int(priority_fee_microlamports).to_bytes(8, "little"), []))
    for _ in range(pairs):
        ixs.append(
            Instruction(
                SPONSOR,
                bytes([3]),
                [
                    AccountMeta(user, True, True),
                    AccountMeta(VAULT, False, True),
                    AccountMeta(tracker, False, True),
                    AccountMeta(SYSVAR_IX, False, False),
                ],
            )
        )
        ixs.append(
            Instruction(
                SYSTEM,
                (2).to_bytes(4, "little") + (1_000_000).to_bytes(8, "little"),
                [AccountMeta(user, True, True), AccountMeta(tip, False, True)],
            )
        )
    return ixs


def split_batches(quota, max_pairs):
    return [min(max_pairs, quota - i) for i in range(0, quota, max_pairs)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", help="read-only simulation (default)")
    ap.add_argument("--broadcast", action="store_true", help="sign and send (requires CONFIRM_BROADCAST=YES + key)")
    ap.add_argument("--pairs-per-tx", type=int, default=0, help="override pairs per tx (bounded by 32/31)")
    ap.add_argument("--priority-fee-micro-lamports", type=int,
                    default=int(os.environ.get("PRIORITY_FEE_MICROLAMPORTS", "0")))
    ap.add_argument("--sol-usd", type=float, default=float(os.environ.get("SOL_USD_PRICE", str(SOL_USD_DEFAULT))))
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    if args.broadcast and args.dry_run:
        raise SystemExit("ABORT: choose either --dry-run or --broadcast")
    do_broadcast = args.broadcast
    if do_broadcast:
        if os.environ.get("CONFIRM_BROADCAST") != "YES":
            raise SystemExit("ABORT: --broadcast requires CONFIRM_BROADCAST=YES")
        keypair = load_keypair()
        if keypair is None:
            raise SystemExit("ABORT: --broadcast requires SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY")
        user = keypair.pubkey()
    else:
        keypair = load_keypair()
        if keypair is not None and not os.environ.get("SOLANA_USER_PUBKEY"):
            user = keypair.pubkey()
        else:
            up = os.environ.get("SOLANA_USER_PUBKEY")
            if not up:
                raise SystemExit("ABORT: dry-run needs SOLANA_USER_PUBKEY (read-only onboarded wallet) or a key env")
            user = Pubkey.from_string(up)

    pre = check_preflight()
    tracker, bump, quota = check_tracker(user)
    priority_fee = max(0, args.priority_fee_micro_lamports)
    max_pairs = 31 if priority_fee > 0 else 32  # 32 pairs = 64 ix exactly; +compute budget ix -> 1 more limit
    pairs_per_tx = args.pairs_per_tx if args.pairs_per_tx > 0 else max_pairs
    if pairs_per_tx > max_pairs:
        raise SystemExit(f"ABORT: pairs-per-tx {pairs_per_tx} exceeds max {max_pairs} (64-instruction/tx limit)")
    batches = split_batches(quota, pairs_per_tx)
    n_txs = len(batches)
    expected_net_lamports = 5000 * (quota - n_txs)
    if expected_net_lamports <= 0:
        raise SystemExit("ABORT: expected net <= 0 lamports")
    user_bal = rpc("getBalance", [str(user), {"commitment": "finalized"}])["value"]
    if user_bal < 890_880:
        raise SystemExit(
            f"ABORT: wallet balance {user_bal} lamports below ~rent-exempt floor 890880; "
            "no 25M-lamport tip float is required (reimbursement precedes tip per pair)"
        )

    # Build first-batch read-only simulation transaction
    n0 = batches[0]
    ixs0 = build_ixs(user, tracker, n0, priority_fee)
    bh = rpc("getLatestBlockhash", [{"commitment": "finalized"}])["value"]["blockhash"]
    msg0 = Message.new_with_blockhash(ixs0, user, Hash.from_string(bh))
    wire0 = bytes([1]) + bytes(64) + bytes(msg0)  # dummy sig; simulate with sigVerify=false
    sim_res = rpc(
        "simulateTransaction",
        [
            base64.b64encode(wire0).decode(),
            {
                "encoding": "base64",
                "sigVerify": False,
                "replaceRecentBlockhash": True,
                "commitment": "finalized",
                "accounts": {"encoding": "base64", "addresses": [str(user), str(tracker), str(VAULT), str(DEFAULT_TIP)]},
            },
        ],
    )
    sim_val = sim_res["value"]
    post = [a["lamports"] if a else None for a in sim_val.get("accounts", [])]
    out = {
        "verdict": "NO-GO (sub-$5 economics + onboarded-wallet/authority gate)",
        "slot": pre["slot"],
        "user": str(user),
        "tracker": str(tracker),
        "tracker_bump": bump,
        "tracker_quota": quota,
        "preflight": pre,
        "user_lamports_pre": user_bal,
        "priority_fee_microlamports": priority_fee,
        "max_pairs_per_tx": max_pairs,
        "batches": batches,
        "num_txs": n_txs,
        "first_batch_simulation": {
            "pairs": n0,
            "tx_bytes": len(wire0),
            "err": sim_val.get("err"),
            "unitsConsumed": sim_val.get("unitsConsumed"),
            "post_lamports_user_tracker_vault_tip": post,
            "logs_tail": sim_val.get("logs", [])[-8:],
        },
        "expected_net_lamports": expected_net_lamports,
        "expected_net_sol": expected_net_lamports / 1e9,
        "expected_net_usd": round(expected_net_lamports / 1e9 * args.sol_usd, 6),
        "note": "Read-only simulation. No transaction signed or sent." if not do_broadcast else "LIVE BROADCAST MODE",
    }
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=2)
    print(json.dumps(out, indent=2))
    if sim_val.get("err") is not None:
        raise SystemExit(f"ABORT: simulation failed: {sim_val.get('err')}")
    if not do_broadcast:
        return

    # Broadcast batches sequentially, re-checking quota and pre-simulating each signed tx.
    remaining = quota
    sent = []
    for batch in batches:
        _, _, cur_quota = check_tracker(user)
        if cur_quota != remaining or cur_quota < batch:
            raise SystemExit(f"ABORT: tracker quota changed before batch (expected {remaining}, got {cur_quota})")
        bh2 = rpc("getLatestBlockhash", [{"commitment": "confirmed"}])["value"]["blockhash"]
        ixs = build_ixs(user, tracker, batch, priority_fee)
        msg = Message.new_with_blockhash(ixs, user, Hash.from_string(bh2))
        tx = Transaction.new_unsigned(msg)
        tx.sign([keypair], msg.recent_blockhash)
        encoded = base64.b64encode(bytes(tx)).decode()
        sim = rpc("simulateTransaction", [encoded, {"encoding": "base64", "sigVerify": True, "commitment": "confirmed"}])["value"]
        if sim.get("err") is not None:
            raise SystemExit(f"ABORT: signed simulation failed: {sim.get('err')}")
        sig = rpc("sendTransaction", [encoded, {"encoding": "base64", "skipPreflight": False, "maxRetries": 3}])
        status = None
        for _ in range(40):
            time.sleep(1.5)
            st = rpc("getSignatureStatuses", [[sig], {"searchTransactionHistory": True}])["value"]
            if st and st[0] is not None:
                status = st[0]
                if status.get("err") is not None or status.get("confirmationStatus") in ("confirmed", "finalized"):
                    break
        if status is None or status.get("err") is not None:
            raise SystemExit(f"ABORT: transaction failed or unconfirmed: sig={sig} status={status}")
        sent.append({"pairs": batch, "signature": sig, "confirmationStatus": status.get("confirmationStatus")})
        remaining -= batch
        print(f"sent batch pairs={batch} sig={sig} status={status.get('confirmationStatus')}", file=sys.stderr)
    out["sent"] = sent
    out["explorer"] = [f"https://solscan.io/tx/{s['signature']}" for s in sent]
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=2)


if __name__ == "__main__":
    main()
