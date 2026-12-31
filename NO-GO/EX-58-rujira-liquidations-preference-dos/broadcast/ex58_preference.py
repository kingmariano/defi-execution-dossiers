#!/usr/bin/env python3
"""
EX-58 Rujira Liquidations (rujira-ghost-credit, THORChain thorchain-1) guarded tx helper.

Bug (real, but NO-GO economically): owner-only AccountMsg::SetPreferenceMsgs stores arbitrary
LiquidateMsg::Repay(denom) without validation. A borrower can arm a preference that makes every
liquidator call revert synchronously (ZeroDebtTokens / NotFound) once the account reaches
adjusted_ltv >= 1. The preference must be set while adjusted_ltv < 0.9. No third party can set it.

This script is READ-ONLY by default. Broadcast never occurs unless --broadcast +
CONFIRM_BROADCAST=YES_I_UNDERSTAND + THOR_MNEMONIC/THOR_PRIVATE_KEY. No key is stored or logged.
Chain-native signed Cosmos SDK tx (protobuf SignMode DIRECT) using only Python stdlib.
"""
import argparse, base64, hashlib, hmac, json, os, sys, time, unicodedata, urllib.request, urllib.parse, urllib.error

CHAIN_ID = "thorchain-1"
GHOST_CREDIT = "thor1ekkt8wfls055t7f7yznj07j0s4mtndkq546swutzv2de7sfcxptq27duyt"
CODE_ID = 211
EXPECTED_CODE_HASH = "aeeee4ce87c3ff1f28cafc8106037f461076a8043024757db59a41cd80611d14"
DEFAULT_RPC = "https://gateway.liquify.com/chain/thorchain_rpc"
DEFAULT_API = "https://gateway.liquify.com/chain/thorchain_api"
DEFAULT_DENOM = "not-a-vault-denom"
DEFAULT_PATH = "m/44'/931'/0'/0/0"

# ---------- bech32 / secp256k1 / BIP32 / RFC6979 (pure stdlib) ----------
CHARSET = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"
def bech32_polymod(values):
    GEN = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3]
    chk = 1
    for v in values:
        b = chk >> 25
        chk = (chk & 0x1ffffff) << 5 ^ v
        for i in range(5):
            chk ^= GEN[i] if ((b >> i) & 1) else 0
    return chk
def bech32_hrp_expand(hrp):
    return [ord(x) >> 5 for x in hrp] + [0] + [ord(x) & 31 for x in hrp]
def bech32_encode(hrp, data):
    values = bech32_hrp_expand(hrp) + data
    polymod = bech32_polymod(values + [0,0,0,0,0,0]) ^ 1
    checksum = [(polymod >> 5 * (5 - i)) & 31 for i in range(6)]
    return hrp + "1" + "".join(CHARSET[d] for d in data + checksum)
def convertbits(data, frombits, tobits, pad=True):
    acc = 0; bits = 0; ret = []; maxv = (1 << tobits) - 1
    for value in data:
        if value < 0 or (value >> frombits): return None
        acc = (acc << frombits) | value; bits += frombits
        while bits >= tobits:
            bits -= tobits; ret.append((acc >> bits) & maxv)
    if pad:
        if bits: ret.append((acc << (tobits - bits)) & maxv)
    elif bits >= frombits or ((acc << (tobits - bits)) & maxv): return None
    return ret

P = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F
N = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141
GX = 0x79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798
GY = 0x483ADA7726A3C4655DA4FBFC0E1108A8FD17B448A68554199C47D08FFB10D4B8
def inv(a, m=P): return pow(a, m-2, m)
def point_add(p1, p2):
    if p1 is None: return p2
    if p2 is None: return p1
    x1,y1 = p1; x2,y2 = p2
    if x1 == x2 and (y1 + y2) % P == 0: return None
    if p1 == p2:
        lam = (3 * x1 * x1) * inv(2 * y1) % P
    else:
        lam = (y2 - y1) * inv(x2 - x1) % P
    x3 = (lam * lam - x1 - x2) % P
    y3 = (lam * (x1 - x3) - y1) % P
    return (x3, y3)
def point_mul(k, point=(GX,GY)):
    result = None; addend = point
    while k:
        if k & 1: result = point_add(result, addend)
        addend = point_add(addend, addend)
        k >>= 1
    return result
def priv_to_pub(priv):
    x, y = point_mul(int.from_bytes(priv, "big"))
    return bytes([2 + (y & 1)]) + x.to_bytes(32, "big")
def pub_to_addr(pub, hrp="thor"):
    h = hashlib.new("ripemd160", hashlib.sha256(pub).digest()).digest()
    return bech32_encode(hrp, convertbits(h, 8, 5))

def bip39_seed(mnemonic, passphrase=""):
    m = unicodedata.normalize("NFKD", " ".join(mnemonic.split())).encode()
    s = unicodedata.normalize("NFKD", passphrase).encode()
    return hashlib.pbkdf2_hmac("sha512", m, b"mnemonic" + s, 2048, 64)
def bip32_priv(seed, path):
    I = hmac.new(b"Bitcoin seed", seed, hashlib.sha512).digest()
    priv, cc = I[:32], I[32:]
    for part in path.split("/")[1:]:
        hardened = part.endswith("'") or part.endswith("h")
        idx = int(part.rstrip("'h")) + (0x80000000 if hardened else 0)
        if hardened:
            data = b"\x00" + priv + idx.to_bytes(4, "big")
        else:
            data = priv_to_pub(priv) + idx.to_bytes(4, "big")
        I = hmac.new(cc, data, hashlib.sha512).digest()
        il = int.from_bytes(I[:32], "big")
        k = (il + int.from_bytes(priv, "big")) % N
        if k == 0 or il >= N: raise ValueError("bip32 invalid child")
        priv, cc = k.to_bytes(32, "big"), I[32:]
    return priv
def rfc6979_k(priv, msg_hash):
    x = priv
    h1 = int.from_bytes(msg_hash, "big") % N
    z = h1.to_bytes(32, "big")
    v = b"\x01" * 32; k = b"\x00" * 32
    k = hmac.new(k, v + b"\x00" + x + z, hashlib.sha256).digest()
    v = hmac.new(k, v, hashlib.sha256).digest()
    k = hmac.new(k, v + b"\x01" + x + z, hashlib.sha256).digest()
    v = hmac.new(k, v, hashlib.sha256).digest()
    while True:
        v = hmac.new(k, v, hashlib.sha256).digest()
        cand = int.from_bytes(v, "big")
        if 1 <= cand < N: return cand
        k = hmac.new(k, v + b"\x00", hashlib.sha256).digest()
        v = hmac.new(k, v, hashlib.sha256).digest()
def ecdsa_sign(priv, msg):
    z = int.from_bytes(hashlib.sha256(msg).digest(), "big")
    k = rfc6979_k(priv, hashlib.sha256(msg).digest())
    R = point_mul(k)
    r = R[0] % N
    s = (pow(k, N-2, N) * (z + r * int.from_bytes(priv, "big"))) % N
    if s > N // 2: s = N - s
    return r.to_bytes(32, "big") + s.to_bytes(32, "big")
def ecdsa_verify(pub, msg, sig):
    x, y = point_mul(int.from_bytes(pub[1:], "big")) if False else (None, None)
    # decompress pubkey y
    x = int.from_bytes(pub[1:], "big")
    yy = (pow(x, 3, P) + 7) % P
    y = pow(yy, (P + 1) // 4, P)
    if (y & 1) != (pub[0] & 1): y = P - y
    r = int.from_bytes(sig[:32], "big"); s = int.from_bytes(sig[32:], "big")
    z = int.from_bytes(hashlib.sha256(msg).digest(), "big")
    w = pow(s, N-2, N)
    u1 = z * w % N; u2 = r * w % N
    pt = point_add(point_mul(u1), point_mul(u2, (x, y)))
    return pt is not None and pt[0] % N == r

# ---------- protobuf ----------
def enc_varint(v):
    v = int(v); out = bytearray()
    while v > 127:
        out.append((v & 127) | 128); v >>= 7
    out.append(v); return bytes(out)
def field_varint(num, v): return enc_varint(num << 3) + enc_varint(v)
def field_bytes(num, b):
    if isinstance(b, str): b = b.encode()
    return enc_varint((num << 3) | 2) + enc_varint(len(b)) + b
def any_msg(type_url, value): return field_bytes(1, type_url) + field_bytes(2, value)
def coin(denom, amount): return field_bytes(1, denom) + field_bytes(2, str(amount))
def msg_execute_contract(sender, contract, msg_dict):
    msg_bytes = json.dumps(msg_dict, separators=(",", ":")).encode()
    val = field_bytes(1, sender) + field_bytes(2, contract) + field_bytes(3, msg_bytes)
    return any_msg("/cosmwasm.wasm.v1.MsgExecuteContract", val)
def build_signed_tx(priv, sender, contract, msg_dict, account_num, sequence, chain_id, gas_limit, fee_rune):
    body = field_bytes(1, msg_execute_contract(sender, contract, msg_dict))
    pub = priv_to_pub(priv)
    pub_any = any_msg("/cosmos.crypto.secp256k1.PubKey", field_bytes(1, pub))
    mode_info = field_bytes(1, field_varint(1, 1))  # ModeInfo.Single{mode=SIGN_MODE_DIRECT(1)}
    signer_info = field_bytes(1, pub_any) + field_bytes(2, mode_info) + field_varint(3, sequence)
    fee = field_bytes(1, coin("rune", int(fee_rune))) + field_varint(2, gas_limit)
    auth_info = field_bytes(1, signer_info) + field_bytes(2, fee)
    sign_doc = field_bytes(1, body) + field_bytes(2, auth_info) + field_bytes(3, chain_id) + field_varint(4, account_num)
    sig = ecdsa_sign(priv, sign_doc)
    assert ecdsa_verify(pub, sign_doc, sig), "self-verify failed"
    tx_raw = field_bytes(1, body) + field_bytes(2, auth_info) + field_bytes(3, sig)
    return tx_raw, hashlib.sha256(sig).hexdigest()

# ---------- THORChain / CosmWasm queries ----------
def http_get(url, timeout=30):
    for i in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "ex58-preference/1.0", "accept": "application/json"})
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return json.loads(r.read().decode())
        except urllib.error.HTTPError as e:
            if e.code == 429 and i < 3:
                time.sleep(2 * (i + 1)); continue
            raise
        except Exception:
            if i == 3: raise
            time.sleep(1 + i)
def http_post(url, payload, timeout=30):
    req = urllib.request.Request(url, data=json.dumps(payload).encode(), headers={"User-Agent": "ex58-preference/1.0", "accept": "application/json", "Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode())
def enc_bytes_field(f, v):
    if isinstance(v, str): v = v.encode()
    return enc_varint((f << 3) | 2) + enc_varint(len(v)) + v
def enc_varint_field(f, v): return enc_varint(f << 3) + enc_varint(v)
def parse_fields(buf):
    out = []; off = 0
    while off < len(buf):
        tag = 0; sh = 0
        while True:
            b = buf[off]; off += 1; tag |= (b & 127) << sh
            if not (b & 128): break
            sh += 7
        f = tag >> 3; w = tag & 7
        if w == 0:
            v = 0; sh = 0
            while True:
                b = buf[off]; off += 1; v |= (b & 127) << sh
                if not (b & 128): break
                sh += 7
        elif w == 1: v = buf[off:off+8]; off += 8
        elif w == 2:
            ln = 0; sh = 0
            while True:
                b = buf[off]; off += 1; ln |= (b & 127) << sh
                if not (b & 128): break
                sh += 7
            v = buf[off:off+ln]; off += ln
        elif w == 5: v = buf[off:off+4]; off += 4
        else: raise ValueError(w)
        out.append((f, v))
    return out
class Thor:
    def __init__(self, rpc, api):
        self.rpc = rpc.rstrip("/"); self.api = api.rstrip("/")
    def height(self):
        return int(http_get(self.rpc + "/abci_info?")["result"]["response"]["last_block_height"])
    def block(self, h):
        d = http_get(f"{self.api}/cosmos/base/tendermint/v1beta1/blocks/{h}")
        hdr = d["block"]["header"]
        return {"height": int(hdr["height"]), "chain_id": hdr["chain_id"], "time": hdr["time"], "hash": d["block_id"]["hash"]}
    def abci(self, path, req, height):
        data = "0x" + req.hex()
        url = f"{self.rpc}/abci_query?path={urllib.parse.quote(json.dumps(path))}&data={data}&height={height}&prove=false"
        res = http_get(url, timeout=45)["result"]["response"]
        if int(res.get("code", 0)) != 0:
            raise RuntimeError(f"ABCI {path} error: {res.get('log')}")
        return base64.b64decode(res.get("value", ""))
    def code_hash(self, code_id, height):
        resp = self.abci("/cosmwasm.wasm.v1.Query/Code", enc_varint_field(1, code_id), height)
        fs = {}
        for f, v in parse_fields(resp): fs.setdefault(f, []).append(v)
        ci = fs[1][0]
        d = {}
        for f, v in parse_fields(ci):
            if f == 3: d["data_hash"] = v.hex()
            if f == 1: d["code_id"] = v if isinstance(v, int) else int.from_bytes(v, "big")
        d["wasm_size"] = len(fs[2][0]) if fs.get(2) else 0
        return d
    def contract_info(self, addr, height):
        resp = self.abci("/cosmwasm.wasm.v1.Query/ContractInfo", enc_bytes_field(1, addr), height)
        fs = {}
        for f, v in parse_fields(resp): fs.setdefault(f, []).append(v)
        ci = fs[2][0]; out = {}
        for f, v in parse_fields(ci):
            if f == 1: out["code_id"] = v if isinstance(v, int) else int.from_bytes(v, "big")
            elif f == 2: out["creator"] = v.decode()
            elif f == 3: out["admin"] = v.decode()
            elif f == 4: out["label"] = v.decode()
        return out
    def query_contract(self, addr, query, height):
        req = enc_bytes_field(1, addr) + enc_bytes_field(2, json.dumps(query, separators=(",", ":")))
        resp = self.abci("/cosmwasm.wasm.v1.Query/SmartContractState", req, height)
        for f, v in parse_fields(resp):
            if f == 1: return json.loads(v.decode())
        raise RuntimeError("empty SmartContractState response")
    def bank_balance(self, addr, denom, height):
        d = http_get(f"{self.api}/cosmos/bank/v1beta1/balances/{addr}?height={height}")
        for b in d.get("balances", []):
            if b.get("denom") == denom: return int(b.get("amount", "0"))
        return 0
    def auth(self, addr):
        try:
            d = http_get(f"{self.api}/cosmos/auth/v1beta1/accounts/{addr}")
        except urllib.error.HTTPError as e:
            if e.code == 404: return None
            raise
        a = d.get("account", {})
        if "base_account" in a: a = a["base_account"]
        if "account_number" not in a: return None
        return {"account_number": int(a["account_number"]), "sequence": int(a.get("sequence", "0"))}
    def broadcast(self, tx_bytes):
        return http_post(f"{self.api}/cosmos/tx/v1beta1/txs", {"tx_bytes": base64.b64encode(tx_bytes).decode(), "mode": "BROADCAST_MODE_SYNC"})

def parse_key_env():
    mnemonic = os.environ.get("THOR_MNEMONIC", "").strip()
    raw = os.environ.get("THOR_PRIVATE_KEY", "").strip()
    if raw:
        if raw.startswith("0x"): raw = raw[2:]
        priv = bytes.fromhex(raw)
        if len(priv) != 32: raise ValueError("THOR_PRIVATE_KEY must be 32-byte hex")
        return priv, "THOR_PRIVATE_KEY"
    if mnemonic:
        seed = bip39_seed(mnemonic, os.environ.get("THOR_MNEMONIC_PASSPHRASE", ""))
        path = os.environ.get("THOR_DERIVATION_PATH", DEFAULT_PATH)
        return bip32_priv(seed, path), f"THOR_MNEMONIC({path})"
    return None, None

def build_message(account_addr, denom):
    return {"account": {"addr": account_addr, "msgs": [{"set_preference_msgs": [{"repay": denom}]}]}}

def main():
    ap = argparse.ArgumentParser(description="EX-58 guarded THORChain preference arming script (NO-GO package)")
    ap.add_argument("mode", nargs="?", default="preflight", choices=["preflight", "plan", "--dry-run", "simulate", "--simulate", "--broadcast", "broadcast"])
    ap.add_argument("--json", action="store_true")
    argv = []
    for a in sys.argv[1:]:
        if a == "--dry-run": argv.append("plan")
        elif a == "--simulate": argv.append("simulate")
        elif a == "--broadcast": argv.append("broadcast")
        else: argv.append(a)
    args = ap.parse_args(argv)
    mode = args.mode

    rpc = os.environ.get("THOR_RPC_URL", DEFAULT_RPC)
    api = os.environ.get("THOR_API_URL", DEFAULT_API)
    denom = os.environ.get("THOR_REPAY_DENOM", DEFAULT_DENOM)
    gas_limit = int(os.environ.get("THOR_GAS_LIMIT", "400000"))
    fee_rune = int(os.environ.get("THOR_FEE_RUNE", "0"))
    th = Thor(rpc, api)
    h = th.height()
    blk = th.block(h)
    if blk["chain_id"] != CHAIN_ID:
        raise SystemExit(f"ABORT: chain_id={blk['chain_id']} expected {CHAIN_ID}")
    # code hash + contract info + config
    ch = th.code_hash(CODE_ID, h)
    if ch.get("data_hash", "").lower() != EXPECTED_CODE_HASH:
        raise SystemExit(f"ABORT: code_id {CODE_ID} hash={ch.get('data_hash')} expected {EXPECTED_CODE_HASH}")
    info = th.contract_info(GHOST_CREDIT, h)
    if info.get("code_id") != CODE_ID:
        raise SystemExit(f"ABORT: ghost-credit code_id={info.get('code_id')} expected {CODE_ID}")
    cfg = th.query_contract(GHOST_CREDIT, {"config": {}}, h)
    if cfg.get("adjustment_threshold") != "0.9" or cfg.get("liquidation_threshold") != "1" or cfg.get("code_id") != 69:
        raise SystemExit(f"ABORT: config changed: {cfg}")

    # sender / key
    priv, key_src = parse_key_env()
    sender = os.environ.get("THOR_ADDRESS", "").strip()
    if priv is not None:
        pub = priv_to_pub(priv); derived = pub_to_addr(pub)
        if sender and sender != derived:
            raise SystemExit(f"ABORT: THOR_ADDRESS={sender} != key-derived {derived}")
        sender = derived
    if not sender:
        raise SystemExit("ABORT: set THOR_ADDRESS for read-only preflight (or THOR_MNEMONIC/THOR_PRIVATE_KEY)")
    # account address
    acct_addr = os.environ.get("THOR_ACCOUNT_ADDR", "").strip()
    if not acct_addr:
        resp = th.query_contract(GHOST_CREDIT, {"accounts": {"owner": sender}}, h)
        accts = resp.get("accounts", [])
        if not accts:
            raise SystemExit(f"ABORT: no ghost-credit account owned by {sender}; create one first (ExecuteMsg::Create)")
        acct_addr = accts[0]["account"]
    acct = th.query_contract(GHOST_CREDIT, {"account": acct_addr}, h)
    if acct.get("owner") != sender:
        raise SystemExit(f"ABORT: account {acct_addr} owner={acct.get('owner')} != sender={sender}")
    prefs = acct.get("liquidation_preferences", {})
    if prefs.get("messages") or prefs.get("order", {}).get("map"):
        raise SystemExit(f"ABORT: account already has liquidation preferences: {prefs}")
    ltv = float(acct.get("ltv", "0"))
    if ltv >= 0.9:
        raise SystemExit(f"ABORT: account adjusted_ltv={ltv} >= adjustment_threshold 0.9; Account tx would fail CheckAccount (cannot arm while unsafe)")
    # denom check: either unknown denom (BORROW NotFound) or registered denom with zero balance (ZeroDebtTokens)
    ratios = cfg.get("collateral_ratios", {})
    if denom in ratios:
        bal = th.bank_balance(acct_addr, denom, h)
        if bal != 0:
            raise SystemExit(f"ABORT: registered denom {denom} has account balance {bal} != 0 (would not trigger ZeroDebtTokens)")
        mechanism = f"registered denom {denom} with zero account balance -> ContractError::ZeroDebtTokens"
    else:
        mechanism = f"unregistered denom '{denom}' -> BORROW.load NotFound (synchronous revert)"
    msg = build_message(acct_addr, denom)
    plan = {
        "ex_id": "EX-58", "chain_id": blk["chain_id"], "height": h, "block_time": blk["time"],
        "ghost_credit": GHOST_CREDIT, "code_id": CODE_ID, "code_hash": ch.get("data_hash"),
        "sender": sender, "account": acct_addr, "account_owner": acct.get("owner"),
        "ltv": acct.get("ltv"), "debts": acct.get("debts"), "collaterals": acct.get("collaterals"),
        "existing_preferences": prefs, "repay_denom": denom, "mechanism": mechanism,
        "execute_msg": msg, "gas_limit": gas_limit, "fee_rune": fee_rune,
        "warning": "NO-GO: owner-only DoS, no positive-net extraction; arming persists a liquidation freeze on YOUR OWN account; only broadcast if you accept economic loss/griefing risk.",
    }
    if args.json:
        print(json.dumps(plan, indent=1))
    else:
        print("=== EX-58 Rujira ghost-credit preference arming (THORChain) ===")
        print(json.dumps({k: plan[k] for k in ("chain_id","height","block_time","ghost_credit","code_id","code_hash","sender","account","account_owner","ltv","repay_denom","mechanism","gas_limit","fee_rune")}, indent=1))
        print("Execute JSON message:")
        print(json.dumps(msg, separators=(",", ":")))

    if mode == "preflight":
        print("PREFLIGHT OK (read-only). No signing, no broadcast.")
        return
    if mode == "plan":
        print("PLAN ONLY: no signing, no broadcast. Use --broadcast only with explicit CONFIRM_BROADCAST.")
        return
    if mode == "simulate":
        print("SIMULATE: public THORChain gateway does not expose a working /cosmos/tx/v1beta1/simulate endpoint (HTTP 501/400).")
        print("SIMULATE UNVERIFIED: use preflight/plan (read-only) as the dry-run; no signature or broadcast performed.")
        print("PREFLIGHT OK (read-only). No signing, no broadcast.")
        return
    # broadcast
    if os.environ.get("CONFIRM_BROADCAST", "") != "YES_I_UNDERSTAND":
        raise SystemExit("ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast")
    if priv is None:
        raise SystemExit("ABORT: set THOR_MNEMONIC or THOR_PRIVATE_KEY for signing")
    auth = th.auth(sender)
    if auth is None:
        raise SystemExit(f"ABORT: no on-chain auth account for {sender}; fund it with RUNE first")
    tx_raw, sighash = build_signed_tx(priv, sender, GHOST_CREDIT, msg, auth["account_number"], auth["sequence"], CHAIN_ID, gas_limit, fee_rune)
    print(f"Broadcasting from {sender} account_number={auth['account_number']} sequence={auth['sequence']} sighash={sighash}")
    res = th.broadcast(tx_raw)
    txr = res.get("tx_response", res)
    print("BROADCAST_RESULT", json.dumps({k: txr.get(k) for k in ("txhash","height","code","raw_log","codespace")}, indent=1))
    if int(txr.get("code", 1)) != 0:
        raise SystemExit(1)

if __name__ == "__main__":
    main()
