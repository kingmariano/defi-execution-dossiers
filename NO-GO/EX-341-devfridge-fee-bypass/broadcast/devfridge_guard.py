#!/usr/bin/env python3
"""EX-341 DevFridge guarded Solana preflight / claim-tx builder (NO-GO package).

Default is READ-ONLY dry-run: it verifies the deployed ProgramData ELF hash, checks live
PASTA tradability/exit liquidity, and reports why the fee-bypass path is not profitable.
No transaction is signed or sent unless ALL of the following are set:
  --broadcast  AND  CONFIRM_BROADCAST=YES  AND  ALLOW_UNPROFITABLE_BROADCAST=YES
  AND a signing key is provided only through env (SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY).

Env var names (never put values in files):
  SOLANA_RPC_URL, SOLANA_KEYPAIR_PATH, SOLANA_PRIVATE_KEY, SOLANA_USER_PUBKEY,
  CONFIRM_BROADCAST, ALLOW_UNPROFITABLE_BROADCAST
"""
import argparse
import base64
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request

from solders.hash import Hash
from solders.instruction import AccountMeta, Instruction
from solders.keypair import Keypair
from solders.message import Message
from solders.pubkey import Pubkey
from solders.signature import Signature
from solders.transaction import Transaction

PROGRAM = Pubkey.from_string("9RY54dNPYTzDyh3TfFqDdt2b2KMM56KW1tw9erRTGQo6")
PROGRAMDATA = "EaQ6fQFEabtVYMYvbnToKVpUxaZHbQvaTDyewLKALPzo"
ELF_SHA256_TRIMMED = "c061dcad27c23f341c4c784d37c2e41f7533e0f2edf1d8ddbed7f1994b0e4e5a"
ELF_SHA256_RAW = "a07cf0c3da70c0df9d36cc0ea63057f38f8abf59d9adc83ed6c82ada80fdd36e"
PASTA_MINT = Pubkey.from_string("39kMeX4HVRW9qbbiHSPbRQ9xeXUF18GrNP6gL61Ppump")
TOKEN_2022 = Pubkey.from_string("TokenzQdBNbLqP5VEhdkAS6EPFLC1PHnBqCXEpPxuEb")
ATA_PROG = Pubkey.from_string("ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL")
SYSTEM_PROG = Pubkey.from_string("11111111111111111111111111111111")
JUPITER_V6 = Pubkey.from_string("JUP6LkbZbjS1jKKwapdHNy74zcZ3tLUZoi5QNyVTaV4")
DISC_CLAIM = bytes([62, 198, 214, 193, 213, 159, 108, 210])
DISC_LOCK = bytes([8, 255, 36, 202, 210, 22, 57, 137])
TX_BASE_FEE = 5000
REDEMPTION_FEE_BPS = 200

DEFAULT_RPCS = ["https://api.mainnet-beta.solana.com", "https://solana-rpc.publicnode.com"]


def rpc_urls():
    env = os.environ.get("SOLANA_RPC_URL")
    return [env] if env else list(DEFAULT_RPCS)


def rpc(method, params):
    last = None
    for attempt in range(8):
        url = rpc_urls()[attempt % len(rpc_urls())]
        req = urllib.request.Request(
            url,
            data=json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode(),
            headers={"Content-Type": "application/json", "User-Agent": "curl/8.5.0"},
        )
        try:
            res = json.load(urllib.request.urlopen(req, timeout=60))
            if "error" in res and res["error"].get("code") in (429, -32005):
                raise RuntimeError(res["error"])
            return res
        except Exception as e:  # noqa: BLE001
            last = e
            time.sleep(0.6 * (attempt + 1))
    raise last


def http_get(url):
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "curl/8.5.0", "Accept": "application/json"})
        r = urllib.request.urlopen(req, timeout=30)
        return {"status": r.status, "body": r.read().decode()}
    except urllib.error.HTTPError as e:
        return {"status": e.code, "body": e.read().decode()}
    except Exception as e:  # noqa: BLE001
        return {"error": str(e)}


def pda(seeds, program):
    return Pubkey.find_program_address(seeds, program)[0]


def ata(owner, mint, token_program=TOKEN_2022):
    return pda([bytes(owner), bytes(token_program), bytes(mint)], ATA_PROG)


def lock_pda(depositor, mint, lock_id):
    return pda([b"lock", bytes(depositor), bytes(mint), int(lock_id).to_bytes(8, "little", signed=False)], PROGRAM)


def burn_pda():
    return pda([b"burn"], PROGRAM)


def check_program_hash():
    res = rpc("getAccountInfo", [PROGRAMDATA, {"encoding": "base64", "commitment": "confirmed"}])
    val = res.get("result", {}).get("value")
    if val is None:
        return {"ok": False, "error": "ProgramData not found"}
    raw = base64.b64decode(val["data"][0])
    elf = raw[45:]
    return {
        "ok": hashlib.sha256(elf.rstrip(b"\x00")).hexdigest() == ELF_SHA256_TRIMMED,
        "elf_len": len(elf),
        "elf_sha256_raw": hashlib.sha256(elf).hexdigest(),
        "elf_sha256_trimmed": hashlib.sha256(elf.rstrip(b"\x00")).hexdigest(),
        "expected_trimmed": ELF_SHA256_TRIMMED,
        "upgrade_slot": int.from_bytes(raw[4:12], "little"),
        "upgrade_authority_opt": raw[12],
    }


def check_pasta_tradability():
    mint = str(PASTA_MINT)
    sol = "So11111111111111111111111111111111111111112"
    out = {}
    for name, inp, outp in [
        ("pasta_to_sol", mint, sol),
        ("sol_to_pasta", sol, mint),
    ]:
        quote = http_get(
            f"https://lite-api.jup.ag/swap/v1/quote?inputMint={inp}&outputMint={outp}&amount=1000000&slippageBps=50"
        )
        out[name] = quote
    ds = http_get("https://api.dexscreener.com/latest/dex/tokens/" + mint)
    pairs = 0
    if ds.get("body"):
        try:
            pairs = len((json.loads(ds["body"]).get("pairs") or []))
        except Exception:  # noqa: BLE001
            pairs = -1
    out["dexscreener_pairs"] = pairs
    tradable = not any(
        ("TOKEN_NOT_TRADABLE" in (out[k].get("body") or "")) or out[k].get("status") != 200
        for k in ("pasta_to_sol", "sol_to_pasta")
    )
    out["tradable"] = tradable
    return out


def load_keypair():
    path = os.environ.get("SOLANA_KEYPAIR_PATH")
    if path:
        with open(os.path.expanduser(path), "r", encoding="utf-8") as f:
            return Keypair.from_json(f.read())
    secret = os.environ.get("SOLANA_PRIVATE_KEY")
    if secret:
        return Keypair.from_base58_string(secret)
    return None


def build_claim_ix(depositor, mint, lock_id, swap_data, min_pasta_out, route_metas):
    lock = lock_pda(depositor, mint, lock_id)
    vault = ata(lock, mint)
    burn = burn_pda()
    fee_ata = ata(burn, mint)
    pasta_ata = ata(burn, PASTA_MINT)
    data = bytearray()
    data += DISC_CLAIM
    data += len(swap_data).to_bytes(4, "little")
    data += swap_data
    data += int(min_pasta_out).to_bytes(8, "little")
    accounts = [
        AccountMeta(depositor, True, True),
        AccountMeta(mint, False, True),
        AccountMeta(ata(depositor, mint), False, True),
        AccountMeta(lock, False, True),
        AccountMeta(vault, False, True),
        AccountMeta(burn, False, False),
        AccountMeta(TOKEN_2022, False, False),
        AccountMeta(ATA_PROG, False, False),
        AccountMeta(SYSTEM_PROG, False, False),
        AccountMeta(PASTA_MINT, False, True),
        AccountMeta(fee_ata, False, True),
        AccountMeta(pasta_ata, False, True),
        AccountMeta(JUPITER_V6, False, False),
    ]
    for m in route_metas:
        accounts.append(AccountMeta(Pubkey.from_string(m["pubkey"]), bool(m.get("is_signer", False)), bool(m.get("is_writable", False))))
    return Instruction(PROGRAM, bytes(data), accounts), {
        "lock": str(lock),
        "vault": str(vault),
        "burn_pda": str(burn),
        "fee_ata": str(fee_ata),
        "pasta_ata": str(pasta_ata),
        "depositor_ata": str(ata(depositor, mint)),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", help="read-only preflight (default)")
    ap.add_argument("--broadcast", action="store_true", help="sign+send only with explicit env confirmations")
    ap.add_argument("--depositor", default="")
    ap.add_argument("--mint", default="")
    ap.add_argument("--lock-id", type=int, default=0)
    ap.add_argument("--swap-data-hex", default="")
    ap.add_argument("--min-pasta-out", type=int, default=1_000_000)
    ap.add_argument("--route-json", default="", help="path to JSON list of extra AccountMeta objects")
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    if args.broadcast and args.dry_run:
        raise SystemExit("ABORT: choose --dry-run or --broadcast, not both")

    slot = rpc("getSlot", [{"commitment": "confirmed"}])["result"]
    epoch = rpc("getEpochInfo", [{"commitment": "confirmed"}])["result"]
    hash_check = check_program_hash()
    pasta = check_pasta_tradability()

    preflight = {
        "slot": slot,
        "epoch": epoch["epoch"],
        "program": str(PROGRAM),
        "programdata": PROGRAMDATA,
        "program_hash": hash_check,
        "pasta_tradability": pasta,
        "economics": {
            "gross_external_extraction_usd": 0.0,
            "note": "Actor locks own tokens and recovers own principal (98% + 2% fee via own LP); no external value transfer. Costs: >=1 PASTA burned (unpriced/non-tradable), pool setup/rent, AMM fee, tx fees. Net <= 0.",
        },
    }
    if not hash_check.get("ok"):
        print(json.dumps({"preflight": preflight, "abort": "program ELF hash mismatch"}, indent=2))
        raise SystemExit("ABORT: deployed ProgramData ELF hash mismatch")

    out = {
        "mode": "broadcast" if args.broadcast else "dry-run",
        "preflight": preflight,
        "verdict": "NO-GO",
        "blockers": [
            "No external value transfer: attacker is depositor of own lock and recovers at most own principal; gross profit $0",
            "PASTA is not tradable (Jupiter TOKEN_NOT_TRADABLE) and has 0 DexScreener pairs; 1 PASTA burned cannot be acquired/valued",
            "Victim locks cannot be claimed: depositor signer + lock depositor constraint verified by exact-ELF LiteSVM test",
        ],
    }

    if args.mint and args.depositor:
        depositor = Pubkey.from_string(args.depositor)
        mint = Pubkey.from_string(args.mint)
        lock_acct = rpc("getAccountInfo", [str(lock_pda(depositor, mint, args.lock_id)), {"encoding": "base64", "commitment": "confirmed"}])["result"]["value"]
        if lock_acct is None:
            print(json.dumps({"preflight": preflight, "error": "lock account not found"}, indent=2))
            raise SystemExit("ABORT: lock account not found")
        route_metas = json.load(open(args.route_json)) if args.route_json else []
        swap_data = bytes.fromhex(args.swap_data_hex) if args.swap_data_hex else b""
        ix, derived = build_claim_ix(depositor, mint, args.lock_id, swap_data, args.min_pasta_out, route_metas)
        out["derived"] = derived

        keypair = load_keypair()
        if keypair is not None:
            payer = keypair.pubkey()
        else:
            pub = os.environ.get("SOLANA_USER_PUBKEY")
            if not pub:
                raise SystemExit("ABORT: dry-run needs SOLANA_USER_PUBKEY (or key in env) as fee payer")
            payer = Pubkey.from_string(pub)
        bh = rpc("getLatestBlockhash", [{"commitment": "confirmed"}])["result"]["value"]["blockhash"]
        msg = Message.new_with_blockhash([ix], payer, Hash.from_string(bh))
        # dummy signatures for sigVerify=false simulation
        import base64 as _b64
        tx = Transaction.populate(msg, [Signature.default() for _ in range(msg.header.num_required_signatures)])
        encoded = _b64.b64encode(bytes(tx)).decode()
        sim = rpc("simulateTransaction", [encoded, {"sigVerify": False, "encoding": "base64", "replaceRecentBlockhash": True}])
        val = sim.get("result", {}).get("value", {})
        out["simulation"] = {
            "err": val.get("err"),
            "unitsConsumed": val.get("unitsConsumed"),
            "logs_tail": (val.get("logs") or [])[-16:],
        }
        if args.broadcast:
            if os.environ.get("CONFIRM_BROADCAST") != "YES":
                raise SystemExit("ABORT: --broadcast requires CONFIRM_BROADCAST=YES")
            if os.environ.get("ALLOW_UNPROFITABLE_BROADCAST") != "YES":
                raise SystemExit("ABORT: NO-GO path; set ALLOW_UNPROFITABLE_BROADCAST=YES only for audit reproduction")
            if keypair is None:
                raise SystemExit("ABORT: --broadcast requires SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY")
            bh2 = rpc("getLatestBlockhash", [{"commitment": "confirmed"}])["result"]["value"]["blockhash"]
            msg2 = Message.new_with_blockhash([ix], keypair.pubkey(), Hash.from_string(bh2))
            tx2 = Transaction.new_unsigned(msg2)
            tx2.sign([keypair], tx2.message.recent_blockhash)
            enc2 = _b64.b64encode(bytes(tx2)).decode()
            sim2 = rpc("simulateTransaction", [enc2, {"sigVerify": True, "encoding": "base64"}])
            if sim2.get("result", {}).get("value", {}).get("err") is not None:
                raise SystemExit("ABORT: signed simulation failed")
            res = rpc("sendTransaction", [enc2, {"encoding": "base64", "skipPreflight": False, "maxRetries": 3}])
            out["signature"] = res.get("result")
            out["explorer"] = f"https://solscan.io/tx/{res.get('result')}"

    print(json.dumps(out, indent=2))
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=2)


if __name__ == "__main__":
    main()
