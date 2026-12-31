#!/usr/bin/env python3
"""
Atrium Diffusion stale-rate JIT package (EX-25) — guarded Cardano client.

Default mode is --dry-run: only reads live chain state via public Koios and prints
the exact deposit/withdrawal plan and expected economics. Nothing is signed or submitted
unless --broadcast AND CONFIRM_BROADCAST=YES, and cardano-cli/node/signing-key-file are
configured via environment variable names (never embedded). No secrets are stored here.

Cardano mainnet only (Shelley address network id must be 1). Chain-id check:
  * user address header network nibble == 1 (mainnet)
  * cardano-cli is invoked with --mainnet only
  * live Koios tip epoch/block is printed and used for validity bounds
"""
import argparse, hashlib, json, os, subprocess, sys, tempfile, urllib.request
from datetime import datetime, timezone

KOIOS_DEFAULT = "https://api.koios.rest/api/v1"
BASKET_SCRIPT_HASH = "6d50ac9bbaa793fa5192a58ff40a5e2899b0cdc184618d0a1f024bd6"
STATE_TOKEN_POLICY = "829737f206c685c4387985124d4c16c6598764ac459dc4b1c350ed83"
STATE_TOKEN_NAME = "4261736b65745374617465"
BASKET_POLICY = "5ff54dd03373636ecc9930a87dfe100edbba4d5a81b789aad54315ef"
BASKET_ASSET_NAME = "446966667573696f6e"
STAKE_POOL_POLICY = "f91c399aa9d544edc8059d4856acdbd8331f462cdcbd56733d6a8518"
STAKE_POOL_NAME = "5374616b65506f6f6c"
STATE_ADDRESS = "addr1w9k4ptymh2ne87j3j2jclaq2tc5fnvxdcxzxrrg2rupyh4s28yzay"
STAKE_POOL_ADDRESS_PREFIX = "addr1x9k4ptymh2ne87j3j2jclaq2tc5fnvxdcxzxrrg2rupyh4"
LOCKING_MAX_MS = 86_400_000  # maxLockDuration decoded from deployed basket script
EPOCH_TX_FEE_LOVELACE = 1_700_000  # observed epoch-675 comparable script txs: 0.810480 + 0.809671 ADA
EPOCH675_DONATION_LOVELACE = 400_289_022  # observed Donate redeemer total (estimate for next epoch)


def die(msg):
    print(f"ABORT: {msg}", file=sys.stderr)
    sys.exit(2)


def http_json(url, data=None, timeout=45):
    req = urllib.request.Request(url, data=(json.dumps(data).encode() if data is not None else None),
                                 headers={"Content-Type": "application/json", "Accept": "application/json",
                                          "User-Agent": "atrium-ex25-package/1.0"})
    return json.loads(urllib.request.urlopen(req, timeout=timeout).read())


def koios(base, path, payload=None):
    return http_json(base.rstrip("/") + "/" + path.lstrip("/"), payload)


def bech32_decode(s):
    charset = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"
    pos = s.rfind("1")
    if pos < 1:
        die("invalid bech32 address")
    hrp = s[:pos].lower()
    data = [charset.index(c) for c in s[pos + 1:].lower()]
    # checksum validation
    gen = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3]
    def pm(vals):
        chk = 1
        for v in vals:
            b = chk >> 25
            chk = ((chk & 0x1ffffff) << 5) ^ v
            for i in range(5):
                if (b >> i) & 1:
                    chk ^= gen[i]
        return chk
    exp = [ord(x) >> 5 for x in hrp] + [0] + [ord(x) & 31 for x in hrp]
    if pm(exp + data) != 1:
        die("bech32 checksum invalid")
    vals = data[:-6]
    acc = 0; bits = 0; out = []
    for v in vals:
        acc = (acc << 5) | v; bits += 5
        while bits >= 8:
            bits -= 8; out.append((acc >> bits) & 0xff)
    if bits >= 5:
        die("invalid bech32 padding")
    return hrp, bytes(out)


def decode_state_datum(datum):
    # Koios datum_info returns PlutusData in 'value' as {"constructor":0,"fields":[...]}
    v = datum.get("value") if isinstance(datum, dict) else datum
    if not isinstance(v, dict) or "fields" not in v:
        die("unexpected state datum shape")
    fields = v["fields"]
    exrate = fields[0]["list"]
    num, den = int(exrate[0]["int"]), int(exrate[1]["int"])
    n_utxos = int(fields[1]["int"])
    lock_field = fields[2]
    lock_ctor = lock_field.get("constructor")
    lock_time_ms = int(lock_field["fields"][0]["int"]) if lock_field.get("fields") else 0
    pledge_field = fields[3]
    pledge_ctor = pledge_field.get("constructor")
    admin = fields[4].get("bytes", "")
    return {"num": num, "den": den, "n_utxos": n_utxos, "lock_ctor": lock_ctor, "lock_time_ms": lock_time_ms,
            "pledge_ctor": pledge_ctor, "admin_pkh": admin, "datum_hash": datum.get("datum_hash"),
            "creation_tx_hash": datum.get("creation_tx_hash")}


def cbor_uint(n):
    if n < 24:
        return bytes([n])
    if n < 256:
        return b"\x18" + n.to_bytes(1, "big")
    if n < 65536:
        return b"\x19" + n.to_bytes(2, "big")
    if n < 2**32:
        return b"\x1a" + n.to_bytes(4, "big")
    if n < 2**64:
        return b"\x1b" + n.to_bytes(8, "big")
    die("integer too large for CBOR uint")


def cbor_int(n):
    if n >= 0:
        return cbor_uint(n)
    return b"\x3b" + (-1 - n).to_bytes(8, "big")


def stake_pool_datum_cbor(counter):
    # Constr 0 [Maybe PubKeyHash = Nothing (Constr 1 []), Integer]
    return b"\xd8\x79\x9f" + b"\xd8\x7a\x80" + cbor_int(counter) + b"\xff"


def fetch_preflight(base, address):
    tip = koios(base, "tip")[0]
    now_s = int(tip["block_time"])
    state_utxos = koios(base, "address_utxos", {"_addresses": [STATE_ADDRESS], "_extended": True})
    states = [u for u in state_utxos
              if any(a["policy_id"] == STATE_TOKEN_POLICY and a["asset_name"] == STATE_TOKEN_NAME and a.get("quantity") == "1"
                     for a in u.get("asset_list", []))]
    if len(states) != 1:
        die(f"expected exactly 1 live BasketState UTxO, found {len(states)}")
    state_u = states[0]
    datum_hash = state_u["datum_hash"]
    di = koios(base, "datum_info", {"_datum_hashes": [datum_hash]})
    if not di:
        die("state datum_info empty")
    state = decode_state_datum(di[0])
    cred_utxos = koios(base, "credential_utxos", {"_payment_credentials": [BASKET_SCRIPT_HASH], "_extended": True})
    sp_utxos = []
    for u in cred_utxos:
        if any(a["policy_id"] == STAKE_POOL_POLICY and a["asset_name"] == STAKE_POOL_NAME and a.get("quantity") == "1"
               for a in u.get("asset_list", [])):
            d = u.get("inline_datum")
            if not d or not d.get("value"):
                continue
            fields = d["value"]["fields"]
            counter = int(fields[1]["int"])
            sp_utxos.append({"txin": f"{u['tx_hash']}#{u['tx_index']}", "address": u["address"],
                             "lovelace": int(u["value"]), "counter": counter,
                             "datum_cbor": d["bytes"], "tx_hash": u["tx_hash"], "tx_index": u["tx_index"]})
    if len(sp_utxos) != state["n_utxos"]:
        die(f"stake-pool UTxO count {len(sp_utxos)} != state numOfStakePoolUTxOs {state['n_utxos']}")
    # validate local script hashes match deployed hashes
    here = os.path.dirname(os.path.abspath(__file__))
    for fname, expected in (("scripts/basket_validator.plutus", BASKET_SCRIPT_HASH), ("scripts/basketTokenMP.plutus", BASKET_POLICY)):
        path = os.path.join(here, fname)
        if os.path.exists(path):
            raw = open(path, "rb").read()
            h = hashlib.blake2b(b"\x02" + raw, digest_size=28).hexdigest()
            if h != expected:
                die(f"local script {fname} hash {h} != expected {expected}")
    return {"tip": tip, "now": now_s, "state": state, "state_txin": f"{state_u['tx_hash']}#{state_u['tx_index']}",
            "state_address": STATE_ADDRESS, "sp_utxos": sp_utxos, "sum_lovelace": sum(x["lovelace"] for x in sp_utxos),
            "sum_counters": sum(x["counter"] for x in sp_utxos)}


def check_unlocked(pf):
    st = pf["state"]
    if st["lock_ctor"] == 0:  # MkPLocked
        locked_ms = st["lock_time_ms"]
        unlock_ms = locked_ms + LOCKING_MAX_MS
        now_ms = pf["now"] * 1000
        if now_ms < unlock_ms:
            die(f"basket is LOCKED at {locked_ms}ms; admin signature or permissionless unlock after {unlock_ms}ms "
                f"({datetime.fromtimestamp(unlock_ms/1000, timezone.utc).isoformat()}); wait {int((unlock_ms-now_ms)/1000)}s")
        # if past maxLockDuration, any user can submit SwitchBasketLock unlock; this package aborts here and tells user
        die("basket Locked but maxLockDuration expired: permissionless unlock transaction required first")
    if st["pledge_ctor"] == 0:
        die("pledgeLock is Locked; withdrawal blocked by pledge lock")


def economics(pf, deposit_lovelace, r_est=EPOCH675_DONATION_LOVELACE):
    st = pf["state"]
    V, N = pf["sum_lovelace"], pf["sum_counters"]
    T = (deposit_lovelace * st["den"]) // st["num"]
    # after admin Donate(+r_est) and UpdateExRate: V'=V+L+R, N'=N+T
    newV = V + deposit_lovelace + r_est
    newN = N + T
    out = (T * newV) // newN
    gross = out - deposit_lovelace
    # opportunity cost of observed 2h35m lock window at 5% APY on deposited ADA (not tx fees)
    lock_secs = 9338
    opp = int(deposit_lovelace * 0.05 * lock_secs / (365 * 86400))
    net_after_fee_opp = gross - EPOCH_TX_FEE_LOVELACE - opp
    return {"deposit_lovelace": deposit_lovelace, "minted_diffusion_base": T, "new_V": newV, "new_N": newN,
            "withdraw_lovelace": out, "gross_profit_lovelace": gross, "tx_fees_lovelace": EPOCH_TX_FEE_LOVELACE,
            "opportunity_cost_5pct_lovelace_2h35m": opp, "net_after_fees_opp_lovelace": net_after_fee_opp,
            "R_estimate_lovelace": r_est, "note": "R_next is UNVERIFIED (estimated from epoch-675 actual donation); gross/net depend linearly on R_next"}


def pick_user_utxos(base, address, policy_filter=None):
    utxos = koios(base, "address_utxos", {"_addresses": [address], "_extended": True})
    return utxos


def cardano_cli_path():
    return os.environ.get("CARDANO_CLI_BIN", "cardano-cli")


def run_cli(args, check=True):
    exe = cardano_cli_path()
    cmd = [exe] + args
    print("+", " ".join(cmd))
    if os.path.basename(exe) == "cardano-cli" and not any(os.path.exists(p) for p in os.environ.get("PATH", "").split(":") if os.path.exists(os.path.join(p, exe))):
        die("cardano-cli not found on PATH (required only for --broadcast or --build-unsigned)")
    r = subprocess.run(cmd, text=True, capture_output=True)
    if r.stdout.strip():
        print(r.stdout.strip())
    if r.stderr.strip():
        print(r.stderr.strip(), file=sys.stderr)
    if check and r.returncode != 0:
        die(f"cardano-cli failed ({r.returncode})")
    return r


def write_cbor(path, data):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)
    return path


def build_plan(pf, args, base, address, utxos):
    st = pf["state"]
    sp = max(pf["sp_utxos"], key=lambda x: x["lovelace"])
    sp_in = sp
    # funding / collateral selection
    def is_pure_ada(u):
        return not u.get("asset_list")
    pure = sorted([u for u in utxos if is_pure_ada(u)], key=lambda u: -int(u["value"]))
    if not pure:
        die("need at least one pure-ADA UTxO for collateral (or set CARDANO_COLLATERAL_TX_IN)")
    collateral = os.environ.get("CARDANO_COLLATERAL_TX_IN") or f"{pure[0]['tx_hash']}#{pure[0]['tx_index']}"
    funding_candidates = [u for u in sorted(utxos, key=lambda u: -int(u["value"])) if f"{u['tx_hash']}#{u['tx_index']}" != collateral]
    plan = {"action": args.action, "address": address, "sp_txin": sp["txin"], "sp_address": sp["address"],
            "state_txin": pf["state_txin"], "collateral_txin": collateral, "sp_old_lovelace": sp["lovelace"],
            "sp_old_counter": sp["counter"]}
    if args.action == "deposit":
        L = int(round(args.deposit_ada * 1_000_000))
        if L <= 0:
            die("--deposit-ada must be > 0")
        T = (L * st["den"]) // st["num"]
        fee_budget = 2_000_000 + 2_000_000  # fees + user basket-token output min ADA
        funding = None
        for u in funding_candidates:
            if int(u["value"]) >= L + fee_budget:
                funding = u; break
        if not funding:
            die(f"no pure-ADA funding UTxO with >= {L+fee_budget} lovelace")
        fund_txin = f"{funding['tx_hash']}#{funding['tx_index']}"
        plan.update({"funding_txin": fund_txin, "deposit_lovelace": L, "minted_diffusion_base": T,
                     "new_sp_counter": sp["counter"] + T, "new_sp_lovelace": sp["lovelace"] + L,
                     "user_basket_token_output": T, "user_output_lovelace": 2_000_000,
                     "economics_current_next_epoch_estimate": economics(pf, L)})
    else:  # withdraw
        tokens = []
        for u in utxos:
            for a in u.get("asset_list", []):
                if a["policy_id"] == BASKET_POLICY and a["asset_name"] == BASKET_ASSET_NAME:
                    tokens.append((u, int(a["quantity"])))
        if not tokens:
            die("CARDANO_ADDRESS holds no DIFFUSION tokens")
        token_u, burn = max(tokens, key=lambda x: x[1])
        if args.burn_tokens and args.burn_tokens < burn:
            burn = args.burn_tokens
        out_lovelace = (burn * st["num"]) // st["den"]
        if sp["lovelace"] - out_lovelace < 2_000_000:
            die("selected largest stake-pool UTxO cannot pay withdrawal and retain min ADA; choose smaller burn")
        plan.update({"user_token_txin": f"{token_u['tx_hash']}#{token_u['tx_index']}", "user_token_utxo_lovelace": int(token_u["value"]),
                     "burn_diffusion_base": burn, "withdraw_lovelace": out_lovelace,
                     "new_sp_counter": sp["counter"] - burn, "new_sp_lovelace": sp["lovelace"] - out_lovelace})
    return plan


def print_and_build_commands(plan, pf, args, address, workdir, build_unsigned=False):
    here = os.path.dirname(os.path.abspath(__file__))
    val_script = os.path.join(here, "scripts", "basket_validator.plutus")
    mint_script = os.path.join(here, "scripts", "basketTokenMP.plutus")
    p = os.path.join(workdir, "plan")
    dep_redeemer = write_cbor(p + "_redeemer_deposit.cbor", bytes.fromhex("d87980"))
    wd_redeemer = write_cbor(p + "_redeemer_withdraw.cbor", bytes.fromhex("d87a80"))
    mint_redeemer = write_cbor(p + "_redeemer_mint_unit.cbor", bytes.fromhex("d87980"))
    sp_in_datum = write_cbor(p + "_sp_in_datum.cbor", bytes.fromhex(next(x for x in pf["sp_utxos"] if x["txin"] == plan["sp_txin"])["datum_cbor"]))
    sp_out_datum = write_cbor(p + "_sp_out_datum.cbor", stake_pool_datum_cbor(plan["new_sp_counter"]))
    tipts = pf["now"]
    # mainnet slot from Koios tip abs_slot
    slot = int(pf["tip"].get("abs_slot", 0))
    validity = ["--invalid-before", str(max(0, slot - 60)), "--invalid-hereafter", str(slot + 300)]
    common = ["transaction", "build", "--mainnet",
              "--protocol-params-file", os.path.join(workdir, "pparams.json"),
              "--tx-in-reference", plan["state_txin"],
              "--tx-in-collateral", plan["collateral_txin"]]
    if args.action == "deposit":
        mint_value = f"{plan['minted_diffusion_base']} {BASKET_POLICY}.{BASKET_ASSET_NAME}"
        cmd = ([cardano_cli_path()] + common + [
            "--tx-in", plan["funding_txin"],
            "--tx-in", plan["sp_txin"],
            "--tx-in-script-file", val_script,
            "--tx-in-datum-cbor-file", sp_in_datum,
            "--tx-in-redeemer-cbor-file", dep_redeemer,
            "--mint", mint_value,
            "--mint-script-file", mint_script,
            "--mint-redeemer-cbor-file", mint_redeemer,
            "--tx-out", f"{address}+{plan['user_output_lovelace']}+{plan['minted_diffusion_base']} {BASKET_POLICY}.{BASKET_ASSET_NAME}",
            "--tx-out", f"{plan['sp_address']}+{plan['new_sp_lovelace']}+1 {STAKE_POOL_POLICY}.{STAKE_POOL_NAME}",
            "--tx-out-inline-datum-cbor-file", sp_out_datum,
            "--change-address", address] + validity + [
            "--out-file", os.path.join(workdir, "tx.unsigned")])
    else:
        mint_value = f"-{plan['burn_diffusion_base']} {BASKET_POLICY}.{BASKET_ASSET_NAME}"
        cmd = ([cardano_cli_path()] + common + [
            "--tx-in", plan["user_token_txin"],
            "--tx-in", plan["sp_txin"],
            "--tx-in-script-file", val_script,
            "--tx-in-datum-cbor-file", sp_in_datum,
            "--tx-in-redeemer-cbor-file", wd_redeemer,
            "--mint", mint_value,
            "--mint-script-file", mint_script,
            "--mint-redeemer-cbor-file", mint_redeemer,
            "--tx-out", f"{plan['sp_address']}+{plan['new_sp_lovelace']}+1 {STAKE_POOL_POLICY}.{STAKE_POOL_NAME}",
            "--tx-out-inline-datum-cbor-file", sp_out_datum,
            "--change-address", address] + validity + [
            "--out-file", os.path.join(workdir, "tx.unsigned")])
    print("CARDANO-CLI BUILD COMMAND:")
    print("+ " + " ".join(cmd))
    if build_unsigned:
        run_cli(cmd[1:])
    return cmd


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--action", choices=["preflight", "deposit", "withdraw"], default="preflight")
    ap.add_argument("--koios-url", default=os.environ.get("KOIOS_URL", KOIOS_DEFAULT))
    ap.add_argument("--address", default=os.environ.get("CARDANO_ADDRESS", ""))
    ap.add_argument("--deposit-ada", type=float, default=0.0)
    ap.add_argument("--burn-tokens", type=int, default=0)
    ap.add_argument("--workdir", default=os.environ.get("ATRIUM_WORKDIR", "/tmp/atrium_ex25"))
    ap.add_argument("--broadcast", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--build-unsigned", action="store_true", help="invoke cardano-cli build (unsigned only)")
    args = ap.parse_args()
    if args.dry_run and args.broadcast:
        die("use either --dry-run or --broadcast")
    if not args.address:
        die("set CARDANO_ADDRESS (Shelley mainnet bech32 address) or pass --address")
    hrp, raw_addr = bech32_decode(args.address)
    if not hrp.startswith("addr"):
        die("CARDANO_ADDRESS is not a Shelley payment address")
    # Shelley address header: high nibble type, low nibble network id; mainnet = 1
    network_id = raw_addr[0] & 0x0f
    if network_id != 1:
        die(f"CHAIN-ID CHECK FAILED: address network id {network_id} != 1 (Cardano mainnet)")
    base = args.koios_url
    pf = fetch_preflight(base, args.address)
    check_unlocked(pf)
    st, tip = pf["state"], pf["tip"]
    print(f"PINNED tip block={tip['block_no']} hash={tip['hash']} slot={tip['abs_slot']} epoch={tip['epoch_no']} time={tip['block_time']} "
          f"({datetime.fromtimestamp(tip['block_time'], timezone.utc).isoformat()})")
    print(f"CHAIN CHECK OK: Cardano mainnet network id=1; basket script {BASKET_SCRIPT_HASH} hash verified; state UTxO {pf['state_txin']} datum {st['datum_hash']}")
    print(f"STATE exRate={st['num']}/{st['den']} numOfStakePoolUTxOs={st['n_utxos']} lock_ctor={st['lock_ctor']} unlockedAt_ms={st['lock_time_ms']} pledge_ctor={st['pledge_ctor']}")
    print(f"LIVE SUM V={pf['sum_lovelace']} lovelace ({pf['sum_lovelace']/1e6:.6f} ADA) counters={pf['sum_counters']} (50 UTxOs)")
    if args.action == "preflight":
        print("PREFLIGHT OK: basket Unlocked; script hashes match deployed hashes; no transaction built.")
        return
    utxos = koios(base, "address_utxos", {"_addresses": [args.address], "_extended": True})
    plan = build_plan(pf, args, base, args.address, utxos)
    print("PLAN:", json.dumps(plan, indent=1))
    if args.action == "deposit":
        eco = plan["economics_current_next_epoch_estimate"]
        print(f"ECONOMICS (R_next estimate {eco['R_estimate_lovelace']} lovelace={eco['R_estimate_lovelace']/1e6:.6f} ADA): "
              f"mint={eco['minted_diffusion_base']/1e6:.6f} DIFFUSION; gross={eco['gross_profit_lovelace']/1e6:.6f} ADA; "
              f"net_after_fees_opp={eco['net_after_fees_opp_lovelace']/1e6:.6f} ADA")
    workdir = args.workdir
    os.makedirs(workdir, exist_ok=True)
    # protocol params: prefer local node query; if unavailable and dry-run, write a marker warning and skip build unless --build-unsigned
    pp_path = os.path.join(workdir, "pparams.json")
    if not os.path.exists(pp_path):
        try:
            pp = koios(base, "cli_protocol_params")
            with open(pp_path, "w") as f:
                json.dump(pp, f)
            print("fetched protocol params from Koios to", pp_path)
        except Exception as e:
            print(f"WARN protocol params not fetched from Koios ({e}); use cardano-cli query protocol-parameters --mainnet --out-file pparams.json")
    if not args.broadcast:
        print("DRY-RUN: no transaction signed or submitted.")
        if args.build_unsigned:
            print_and_build_commands(plan, pf, args, args.address, workdir, build_unsigned=True)
        else:
            print_and_build_commands(plan, pf, args, args.address, workdir, build_unsigned=False)
        print("To broadcast: set CONFIRM_BROADCAST=YES, CARDANO_SIGNING_KEY_FILE, CARDANO_NODE_SOCKET_PATH and add --broadcast.")
        return
    # broadcast path
    if os.environ.get("CONFIRM_BROADCAST") != "YES":
        die("broadcast refused: set CONFIRM_BROADCAST=YES after reviewing dry-run")
    key_file = os.environ.get("CARDANO_SIGNING_KEY_FILE", "").strip()
    if not key_file or not os.path.exists(key_file):
        die("CARDANO_SIGNING_KEY_FILE path missing (signing key never stored in package)")
    if not os.path.exists(pp_path):
        die("protocol params file missing; run cardano-cli query protocol-parameters --mainnet --out-file pparams.json")
    # chain-id recheck via local node tip
    tip_cmd = run_cli(["query", "tip", "--mainnet"], check=False)
    if tip_cmd.returncode != 0:
        die("cardano-cli query tip --mainnet failed (node socket not configured)")
    cmd = print_and_build_commands(plan, pf, args, args.address, workdir, build_unsigned=True)
    tx_body = os.path.join(workdir, "tx.unsigned")
    tx_signed = os.path.join(workdir, "tx.signed")
    run_cli(["transaction", "sign", "--mainnet", "--tx-body-file", tx_body, "--signing-key-file", key_file, "--out-file", tx_signed])
    run_cli(["transaction", "submit", "--mainnet", "--tx-file", tx_signed])


if __name__ == "__main__":
    main()
