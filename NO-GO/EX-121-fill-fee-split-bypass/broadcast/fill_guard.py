#!/usr/bin/env python3
"""EX-121 Fill guarded preflight / broadcast script (Solana mainnet-beta).

Default DRY_RUN=1: read-only live preflight; never signs or broadcasts.
--broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND and a Solana payer key in
env (SOLANA_SECRET_KEY or PAYER_KEYPAIR, base58 or JSON byte array); keys are
read from env only and never printed/logged. The script refuses to broadcast
unless an attacker-owned Fill launch has >0 accrued quote-token fees, because
the finding is NO-GO while live accrued fees are 0.
"""
import os, sys, json, base64, hashlib, urllib.request, urllib.error, struct

PROGRAM = "E9LYviVWVu5wk7FedgVU4bEphgXYnDf1Q5FXWx1ER7HX"
EXPECTED_ELF_SHA256 = "e677050909481b1d40982eddfa0ed993372988ba3d981f4cc8d216527fe7b0c5"
DLMM_PROGRAM = "dPro1D5wiqnGMH8vMDG23jh35btTHoWdyqXjqkqxe8n"
WSOL = "So11111111111111111111111111111111111111112"
QUOTE_ALLOWLIST = "4tx3anUTjQf8HaHVCXxWiLScWDAgDxY9KLEVorFkk8tr"
PAD_CONFIG = "2a647xB3RRRdmCaSGgs7YMhRJHwxwhd7SELs5u1Gmpfw"
LAUNCHES = [
    ("PEEPEE", "22QC3s7K1b67sV9L8yAokvesr8fXNw4nz1bCxWxMkWSJ", "ESyZSRUrWAKgBQdpuu9dB34gCVrgTZFq8oVNQNuZkmzu"),
    ("FILLTEST", "25cefCHUuG6kSrwWAyp8fa7JCrpS2PjxWVe9CRxfoXpr", "3BYY34bXVXdCHQdbPXd7q4Q5cgQVJ7PygGTffTvpymQJ"),
    ("TINGLE", "66eDGfKPREZVmx2e7BZkVA79uLkdVUcmKqq6dh7PsgcX", "CNUxdLSY3PRvTgDAiWTLc6NaQcwNYUZ1Kr9NHVagiH6p"),
    ("CA", "8E9xx37dod6fpzj6Yjei9Jn8kawdHhngErRULDSq1xfU", "D2b2Uhxk3RivmZFuyqXJiHmHLHxxDrNg5ieoZamNyH6x"),
    ("ENTRY", "GoME5QFh3mndC27XWKpUMg4sQQocH8bknkx6Tg61Up7s", "3ZsmF4zHJpz6MPHfnUi4Wu1yYDbC26e9ttLPDUnkdeo8"),
    ("FILL", "HHynVZkJVq6A8ZWKtVn4dQgSBFketn5ePhnBUnjK32jD", "FnkUGyGzZs145K7WUpoSKzkeisLtqB1y43CkUEmSM22b"),
    ("FAIRCOIN", "J6Qqtv2QtGbVbqdirDzr3tc9ejUMoYh7k1dk7ZreG696", "5dpxBQKcjef2VnkNnL2V45gjMek6SLtEtzMXrtsQLcUy"),
]
B58 = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
def b58e(b):
    n = int.from_bytes(b, "big"); out = ""
    while n: n, r = divmod(n, 58); out = B58[r] + out
    pad = len(b) - len(b.lstrip(b"\x00"))
    return "1" * pad + out
def b58d(s):
    n = 0
    for c in s: n = n * 58 + B58.index(c)
    b = n.to_bytes((n.bit_length() + 7) // 8, "big") if n else b""
    return b"\x00" * (len(s) - len(s.lstrip("1"))) + b

def rpc(url, method, params, timeout=45):
    req = urllib.request.Request(url, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),
                                 headers={"Content-Type":"application/json","User-Agent":"Mozilla/5.0"})
    try:
        d = json.loads(urllib.request.urlopen(req, timeout=timeout).read())
    except urllib.error.HTTPError as e:
        raise RuntimeError(f"RPC HTTP {e.code}: {e.read().decode()[:300]}")
    if "error" in d: raise RuntimeError(f"RPC error: {d['error']}")
    return d["result"]

def get_accounts(url, keys):
    res = rpc(url, "getMultipleAccounts", [keys, {"encoding":"base64","commitment":"finalized"}])
    return res["context"]["slot"], res["value"]

def key_from_env():
    """Read payer key from env only; return (pubkey_str, key_material_present). Never prints key."""
    raw = os.environ.get("SOLANA_SECRET_KEY") or os.environ.get("PAYER_KEYPAIR") or ""
    if not raw: return None, False
    try:
        from solders.keypair import Keypair
        if raw.strip().startswith("["):
            kp = Keypair.from_bytes(bytes(json.loads(raw)))
        else:
            kp = Keypair.from_base58_string(raw.strip())
        return str(kp.pubkey()), True
    except Exception:
        return None, True

def preflight(rpc_url, attacker=None):
    prog_keys = [PROGRAM, DLMM_PROGRAM, WSOL, QUOTE_ALLOWLIST, PAD_CONFIG]
    launch_keys = []
    for _, l, q in LAUNCHES: launch_keys += [l, q]
    keys = list(dict.fromkeys(prog_keys + launch_keys))
    slot, vals = get_accounts(rpc_url, keys)
    accts = {k: v for k, v in zip(keys, vals)}
    # Program account -> ProgramData -> ELF hash
    prog = accts.get(PROGRAM)
    if not prog: raise RuntimeError("Fill program account missing")
    prog_raw = base64.b64decode(prog["data"][0])
    programdata_pk = b58e(prog_raw[4:36])
    _, pdvals = get_accounts(rpc_url, [programdata_pk])
    pd = pdvals[0]
    if not pd: raise RuntimeError("ProgramData missing")
    pd_raw = base64.b64decode(pd["data"][0])
    idx = pd_raw.find(b"\x7fELF")
    elf = pd_raw[idx:] if idx >= 0 else b""
    elf_sha = hashlib.sha256(elf).hexdigest() if elf else ""
    upgrade_auth = b58e(pd_raw[13:45]) if len(pd_raw) >= 45 else None
    upgrade_slot = int.from_bytes(pd_raw[4:12], "little") if len(pd_raw) >= 12 else None
    # Allowlist/config unchanged? record length/lamports/hash
    allow = accts.get(QUOTE_ALLOWLIST)
    allow_hash = hashlib.sha256(base64.b64decode(allow["data"][0])).hexdigest() if allow else None
    launch_info = []
    total_all = 0
    attacker_owned = 0
    for sym, launch_pk, quote_pk in LAUNCHES:
        la = accts.get(launch_pk); qa = accts.get(quote_pk)
        creator = None; status_byte = None
        if la:
            lraw = base64.b64decode(la["data"][0])
            creator = b58e(lraw[40:72]) if len(lraw) >= 72 else None
            status_byte = lraw[4] if len(lraw) > 4 else None
        bal = None
        if qa:
            qraw = base64.b64decode(qa["data"][0])
            if len(qraw) == 165: bal = int.from_bytes(qraw[64:72], "little")
        total_all += bal or 0
        if attacker and creator == attacker: attacker_owned += bal or 0
        launch_info.append({"symbol":sym,"launch":launch_pk,"launch_exists":la is not None,
                            "creator":creator,"launch_quote":quote_pk,"quote_raw_amount":bal})
    return {
        "slot_finalized": slot,
        "program": PROGRAM,
        "programdata": programdata_pk,
        "program_elf_sha256": elf_sha,
        "program_elf_matches_dossier": elf_sha == EXPECTED_ELF_SHA256,
        "upgrade_authority": upgrade_auth,
        "upgrade_slot": upgrade_slot,
        "dlmm_program": DLMM_PROGRAM,
        "allowlist_sha256": allow_hash,
        "launches": launch_info,
        "total_live_quote_fees_raw": total_all,
        "attacker_pubkey": attacker,
        "attacker_owned_accrued_raw": attacker_owned,
    }

def main():
    args = sys.argv[1:]
    mode = "dry-run"
    rpc_url = os.environ.get("SOLANA_RPC_URL", "https://api.mainnet-beta.solana.com")
    if "--rpc-url" in args:
        rpc_url = args[args.index("--rpc-url") + 1]
    if "--broadcast" in args:
        mode = "broadcast"
    if "--dry-run" in args:
        mode = "dry-run"
    dry_env = os.environ.get("DRY_RUN", "1")
    if dry_env == "0" and "--dry-run" not in args:
        mode = "broadcast"
    pubkey, key_present = (None, False)
    if mode == "broadcast":
        pubkey, key_present = key_from_env()
        if not os.environ.get("CONFIRM_BROADCAST") == "YES_I_UNDERSTAND":
            print("ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast"); return 1
        if not key_present or not pubkey:
            print("ABORT: Solana payer key missing from env (SOLANA_SECRET_KEY or PAYER_KEYPAIR base58/JSON array)"); return 1
        if not os.environ.get("SOLANA_RPC_URL"):
            print("ABORT: set SOLANA_RPC_URL for broadcast"); return 1
    else:
        # never read key in dry-run
        if os.environ.get("SOLANA_SECRET_KEY") or os.environ.get("PAYER_KEYPAIR"):
            print("ABORT: DRY_RUN=1: do not supply a secret key in env; read-only preflight only"); return 1
    try:
        pf = preflight(rpc_url, pubkey)
    except Exception as e:
        print("ABORT: preflight failed:", str(e)[:500]); return 1
    print(json.dumps(pf, indent=1))
    if not pf["program_elf_matches_dossier"]:
        print("ABORT: program ELF hash changed from dossier; bug may be fixed/upgraded"); return 1
    if mode == "dry-run":
        print("DRY_RUN_OK_NO_BROADCAST: live accrued quote fees all launches =", pf["total_live_quote_fees_raw"],
              "; verdict NO-GO while 0; no transaction sent.")
        return 0
    # Broadcaster is guarded: this finding is NO-GO because no live accrued fees exist.
    if pf["attacker_owned_accrued_raw"] == 0:
        print("ABORT: NO-GO - 0 accrued quote fees on attacker-owned launches; nothing to claim/swap. "
              "No transaction signed or broadcast.")
        return 1
    print("ABORT: live accrued fees >0 path not enabled in this guarded NO-GO package; build/simulate "
          "pro_cpi claim_fee+swap against the attacker-owned launch with fresh snapshot and audit first.")
    return 1

if __name__ == "__main__":
    raise SystemExit(main())
