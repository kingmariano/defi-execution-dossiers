#!/usr/bin/env python3
"""EX-416 TRONSAVE MultiSender bulksendToken — guarded dry-run/broadcast script (Tron mainnet).

Default mode is DRY-RUN: read-only preflight + live simulation + economics, no signing.
Broadcast requires ALL of:
  --broadcast
  CONFIRM_BROADCAST=I_UNDERSTAND_SEND_TRON_TX
  ACK_NO_GO=I_ACCEPT_SUB_5_DRAIN          (this dossier is NO-GO: gross 3 USDT ≈ $2.997 < $5)
  TRON_PRIVATE_KEY=<your key in env only> (or PRIVATE_KEY)
  optional TRON_RPC_URL=<node URL>         (no key-bearing URL in files)
It never prints the key. It never signs unless --broadcast and all confirmations pass.

Read-only preflight checks:
  - chain id 0x2b6653dc (728126428)
  - deployed MultiSender runtime sha256 == 2c118dab... (3,481 bytes)
  - MultiSender USDT balance == 3,000,000 raw (3.0 USDT); abort if state changed
  - triggerconstantcontract bulksendToken(USDT,[owner,owner],[0,balance],fresh_uid)
    returns result.result=true, emits Transfer(MultiSender -> owner, balance)
  - economics recomputed from live prices and live TronSave energy quote
"""
import argparse
import hashlib
import json
import os
import sys
import time
import urllib.request

from eth_abi import encode
from eth_utils import keccak

DEFAULT_RPC = "https://tron-rpc.publicnode.com"
DEFAULT_JSONRPC = "https://tron-rpc.publicnode.com/jsonrpc"
TRONGRID_JSONRPC = "https://api.trongrid.io/jsonrpc"
USDT = "TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t"
MULTISENDER = "TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC"
DEFAULT_RECEIVER = "T9yD14Nj9j7xAB4dbGeiX9h8upPPuQyPkv"  # example unprivileged, 0 USDT, unactivated
EXPECTED_CODE_SHA256 = "2c118dab906b4afc65f696c230a7dcfc5f8abd22bfdd7cdc952b568ecba6e7cd"
EXPECTED_CODE_LEN = 3481
EXPECTED_BALANCE_RAW = 3_000_000
SELECTOR = "bulksendToken(address,address[],uint256[],bytes32)"
TRANSFER_TOPIC = "ddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef"
CONFIRM_PHRASE = "I_UNDERSTAND_SEND_TRON_TX"
ACK_PHRASE = "I_ACCEPT_SUB_5_DRAIN"
FEE_LIMIT_DEFAULT = 30_000_000  # sun = 30 TRX (covers 177,885 energy burn + dynamic max + bandwidth)

B58 = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
B58D = {c: i for i, c in enumerate(B58)}


def b58dec(s):
    n = 0
    for c in s:
        if c not in B58D:
            raise ValueError("invalid base58 address")
        n = n * 58 + B58D[c]
    b = n.to_bytes((n.bit_length() + 7) // 8, "big")
    pad = len(s) - len(s.lstrip("1"))
    return b"\x00" * pad + b


def b58check(hex40_with_version):
    raw = bytes.fromhex(hex40_with_version)
    chk = hashlib.sha256(hashlib.sha256(raw).digest()).digest()[:4]
    b = raw + chk
    n = int.from_bytes(b, "big")
    out = ""
    while n:
        n, r = divmod(n, 58)
        out = B58[r] + out
    for byte in b:
        if byte == 0:
            out = "1" + out
        else:
            break
    return out


def t20(addr):
    raw = b58dec(addr)
    if len(raw) != 25 or raw[0] != 0x41:
        raise ValueError("not a Tron mainnet T-address")
    return "0x" + raw[1:-4].hex()


def post(url, body, retries=4):
    last = None
    for i in range(retries):
        try:
            req = urllib.request.Request(
                url,
                data=json.dumps(body).encode(),
                headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"},
            )
            return json.load(urllib.request.urlopen(req, timeout=40))
        except Exception as e:
            last = str(e)
            time.sleep(1.5 + i * 2)
    raise RuntimeError("HTTP POST failed: %s" % last)


def get_json(url, retries=4):
    last = None
    for i in range(retries):
        try:
            req = urllib.request.Request(
                url, headers={"User-Agent": "Mozilla/5.0", "Accept": "application/json"}
            )
            return json.load(urllib.request.urlopen(req, timeout=40))
        except Exception as e:
            last = str(e)
            time.sleep(1.5 + i * 2)
    raise RuntimeError("HTTP GET failed: %s" % last)


def node(rpc, path, body):
    return post(rpc.rstrip("/") + path, body)


def get_code(jsonrpc, addr):
    try:
        r = post(
            jsonrpc,
            {
                "jsonrpc": "2.0",
                "id": 1,
                "method": "eth_getCode",
                "params": [t20(addr), "latest"],
            },
        )
        code = r.get("result")
        if isinstance(code, str) and code.startswith("0x"):
            return code
    except Exception:
        pass
    r = post(
        TRONGRID_JSONRPC,
        {"jsonrpc": "2.0", "id": 1, "method": "eth_getCode", "params": [t20(addr), "latest"]},
    )
    return r.get("result")


def derive_address(priv_hex):
    from eth_keys import keys

    pk = keys.PrivateKey(bytes.fromhex(priv_hex))
    pub = pk.public_key.to_bytes()
    return b58check("41" + keccak(pub)[-20:].hex())


def parse_transfers(logs):
    out = []
    for lg in logs or []:
        topics = lg.get("topics") or []
        if len(topics) >= 3 and topics[0].lower() == TRANSFER_TOPIC:
            out.append(
                {
                    "from": topics[1][-40:].lower(),
                    "to": topics[2][-40:].lower(),
                    "amount_raw": int(lg.get("data", "0") or "0", 16),
                }
            )
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", help="read-only preflight (default)")
    ap.add_argument("--broadcast", action="store_true", help="explicit broadcast (requires env confirmations)")
    ap.add_argument("--receiver", default=None, help="receiver address in dry-run (default env/example)")
    args = ap.parse_args()
    if args.dry_run and args.broadcast:
        print("ERROR: choose one of --dry-run or --broadcast", file=sys.stderr)
        return 2
    dry_run = not args.broadcast

    rpc = os.environ.get("TRON_RPC_URL", DEFAULT_RPC)
    jsonrpc = os.environ.get("TRON_JSONRPC_URL", DEFAULT_JSONRPC)

    if args.broadcast:
        if os.environ.get("CONFIRM_BROADCAST") != CONFIRM_PHRASE:
            print("ABORT: broadcast requires CONFIRM_BROADCAST=%s" % CONFIRM_PHRASE, file=sys.stderr)
            return 2
        if os.environ.get("ACK_NO_GO") != ACK_PHRASE:
            print(
                "ABORT: dossier is NO-GO (gross ~$2.997 < $5). Broadcast also requires ACK_NO_GO=%s"
                % ACK_PHRASE,
                file=sys.stderr,
            )
            return 2
        priv_hex = os.environ.get("TRON_PRIVATE_KEY") or os.environ.get("PRIVATE_KEY")
        if not priv_hex:
            print("ABORT: set TRON_PRIVATE_KEY (or PRIVATE_KEY) in env only", file=sys.stderr)
            return 2
        try:
            clean = priv_hex[2:] if priv_hex.startswith("0x") else priv_hex
            if len(clean) != 64:
                raise ValueError("private key must be 32 bytes hex")
            owner = derive_address(clean)
        except Exception as e:
            print("ABORT: invalid private key in env: %s" % type(e).__name__, file=sys.stderr)
            return 2
        secret_clean = clean
    else:
        owner = args.receiver or os.environ.get("RECEIVER_ADDRESS", DEFAULT_RECEIVER)
        try:
            t20(owner)
        except Exception as e:
            print("ABORT: bad receiver address: %s" % e, file=sys.stderr)
            return 2
        secret_clean = None

    # 1) chain id
    try:
        cid = post(jsonrpc, {"jsonrpc": "2.0", "id": 1, "method": "eth_chainId", "params": []}).get("result")
    except Exception:
        cid = None
    if cid is not None and cid.lower() != "0x2b6653dc":
        print("ABORT: wrong chain id %s (expected 0x2b6653dc Tron mainnet)" % cid, file=sys.stderr)
        return 2

    # 2) fresh pin
    blk = node(rpc, "/wallet/getnowblock", {})
    braw = blk.get("block_header", {}).get("raw_data", {})
    block_num = braw.get("number")
    block_ts = braw.get("timestamp")

    # 3) deployed runtime code
    code_hex = get_code(jsonrpc, MULTISENDER)
    if not isinstance(code_hex, str) or not code_hex.startswith("0x"):
        print("ABORT: could not read MultiSender bytecode", file=sys.stderr)
        return 2
    code = bytes.fromhex(code_hex[2:])
    code_hash = hashlib.sha256(code).hexdigest()
    if len(code) != EXPECTED_CODE_LEN or code_hash != EXPECTED_CODE_SHA256:
        print(
            "ABORT: MultiSender bytecode changed (len=%d sha256=%s; expected len=%d sha256=%s)"
            % (len(code), code_hash, EXPECTED_CODE_LEN, EXPECTED_CODE_SHA256),
            file=sys.stderr,
        )
        return 2

    # 4) live contract USDT balance
    def usdt_balance(who):
        par = encode(["address"], [t20(who)]).hex()
        r = node(
            rpc,
            "/wallet/triggerconstantcontract",
            {
                "owner_address": owner,
                "contract_address": USDT,
                "function_selector": "balanceOf(address)",
                "parameter": par,
                "visible": True,
            },
        )
        cr = r.get("constant_result")
        if not cr:
            return None
        return int(cr[0], 16)

    balance = usdt_balance(MULTISENDER)
    if balance is None:
        print("ABORT: could not read MultiSender USDT balance", file=sys.stderr)
        return 2
    if balance != EXPECTED_BALANCE_RAW:
        print(
            "ABORT: MultiSender USDT balance changed: live=%d raw, expected=%d raw (3.0 USDT); "
            "re-evaluate economics/state before any execution"
            % (balance, EXPECTED_BALANCE_RAW),
            file=sys.stderr,
        )
        return 2

    # 5) simulate with fresh uniqueId
    uid = os.urandom(32)
    sim_args = encode(
        ["address", "address[]", "uint256[]", "bytes32"],
        [t20(USDT), [t20(owner), t20(owner)], [0, balance], uid],
    ).hex()
    sim = node(
        rpc,
        "/wallet/triggerconstantcontract",
        {
            "owner_address": owner,
            "contract_address": MULTISENDER,
            "function_selector": SELECTOR,
            "parameter": sim_args,
            "visible": True,
            "call_value": 0,
        },
    )
    sim_result = sim.get("result") or {}
    if not sim_result.get("result"):
        print("ABORT: simulation failed: %s" % json.dumps(sim_result), file=sys.stderr)
        return 2
    transfers = parse_transfers(sim.get("logs"))
    ms_hex = t20(MULTISENDER)[2:].lower()
    owner_hex = t20(owner)[2:].lower()
    drain = [
        t
        for t in transfers
        if t["from"] == ms_hex and t["to"] == owner_hex and t["amount_raw"] == balance
    ]
    if not drain:
        print("ABORT: simulation did not emit expected Transfer(MultiSender -> owner, balance)", file=sys.stderr)
        return 2
    energy_used = sim.get("energy_used")
    tx = sim.get("transaction") or {}
    if not tx.get("raw_data_hex") or not tx.get("txID"):
        print("ABORT: node did not return unsigned transaction", file=sys.stderr)
        return 2
    if hashlib.sha256(bytes.fromhex(tx["raw_data_hex"])).hexdigest() != tx["txID"]:
        print("ABORT: txID does not match sha256(raw_data_hex)", file=sys.stderr)
        return 2

    # 6) economics (live)
    prices = get_json("https://coins.llama.fi/prices/current/coingecko:tron,coingecko:tether")
    trx_usd = prices["coins"]["coingecko:tron"]["price"]
    usdt_usd = prices["coins"]["coingecko:tether"]["price"]
    gross_usd = balance / 1e6 * usdt_usd
    burn_trx = (energy_used or 0) * 100 / 1e6  # getEnergyFee=100 sun/energy
    tronsave_trx = None
    try:
        req = urllib.request.Request(
            "https://api.tronsave.io/v2/estimate-buy-resource",
            data=json.dumps(
                {
                    "resourceAmount": energy_used,
                    "durationSec": 900,
                    "resourceType": "ENERGY",
                    "unitPrice": "SLOW",
                }
            ).encode(),
            headers={
                "Content-Type": "application/json",
                "User-Agent": "Mozilla/5.0",
                "Origin": "https://tronsave.io",
                "Referer": "https://tronsave.io/",
            },
        )
        q = json.load(urllib.request.urlopen(req, timeout=30))
        if q.get("data", {}).get("estimateTrx"):
            tronsave_trx = q["data"]["estimateTrx"] / 1e6
    except Exception:
        pass
    best_energy_trx = min(x for x in [burn_trx, tronsave_trx] if x is not None)
    net_rent_usd = gross_usd - (tronsave_trx or burn_trx) * trx_usd
    net_burn_usd = gross_usd - burn_trx * trx_usd
    net_best_usd = gross_usd - best_energy_trx * trx_usd
    raw_tx_bytes = len(tx["raw_data_hex"]) // 2
    signed_est_bytes = raw_tx_bytes + 65 + 4
    bandwidth_trx_worst = max(0, signed_est_bytes - 600) * 1000 / 1e6
    economic_gate_pass = gross_usd >= 5.0 and net_best_usd >= 5.0

    # 7) receiver account/resources (informational in dry-run; enforced in broadcast)
    acct = node(rpc, "/wallet/getaccount", {"address": owner, "visible": True})
    res = node(rpc, "/wallet/getaccountresource", {"address": owner, "visible": True})
    exists = bool(acct)
    available_energy = 0
    if isinstance(res, dict):
        available_energy = max(
            0,
            int(res.get("EnergyLimit", 0) or 0) - int(res.get("EnergyUsed", 0) or 0),
        )
    trx_sun = int(acct.get("balance", 0) or 0) if isinstance(acct, dict) else 0
    trx_needed_burn_sun = int((energy_used or 0) * 100 + bandwidth_trx_worst * 1e6)

    plan = {
        "mode": "broadcast" if args.broadcast else "dry-run",
        "chain_id": 728126428,
        "pinned_block": block_num,
        "pinned_timestamp_ms": block_ts,
        "owner_address": owner,
        "contract_address": MULTISENDER,
        "contract_code_sha256": code_hash,
        "contract_code_len": len(code),
        "usdt_balance_raw": balance,
        "usdt_balance_ui": balance / 1e6,
        "simulation_result": sim_result,
        "simulation_energy_used": energy_used,
        "simulation_energy_penalty": sim.get("energy_penalty"),
        "simulation_drain_verified": True,
        "unsigned_tx_txID": tx["txID"],
        "raw_data_bytes": raw_tx_bytes,
        "prices": {"trx_usd": trx_usd, "usdt_usd": usdt_usd},
        "economics": {
            "gross_usd": round(gross_usd, 6),
            "burn_energy_trx": round(burn_trx, 6),
            "burn_energy_usd": round(burn_trx * trx_usd, 6),
            "tronsave_energy_trx_900s": round(tronsave_trx, 6) if tronsave_trx else None,
            "tronsave_energy_usd_900s": round(tronsave_trx * trx_usd, 6) if tronsave_trx else None,
            "net_burn_usd": round(net_burn_usd, 6),
            "net_tronsave_usd": round(net_rent_usd, 6),
            "net_best_energy_usd": round(net_best_usd, 6),
            "bandwidth_worst_trx_if_no_free": round(bandwidth_trx_worst, 6),
            "economic_gate_pass_ge_5usd": economic_gate_pass,
            "verdict_note": "NO-GO at current state: gross 3 USDT < $5 and net negative at live TronSave 65 SUN/energy",
        },
        "receiver_state": {
            "account_exists": exists,
            "trx_sun": trx_sun,
            "available_energy_staked": available_energy,
            "trx_needed_if_burn_sun": trx_needed_burn_sun,
        },
        "preflight_checks": "PASS (code hash, balance 3,000,000 raw, simulation drain log, txID hash)",
        "broadcast": False,
    }

    if args.broadcast:
        if not exists:
            print("ABORT: owner account does not exist/is not activated on Tron", file=sys.stderr)
            return 2
        if available_energy < (energy_used or 0):
            # no sufficient staked energy: script does not rent energy, require TRX for burn + bandwidth
            if trx_sun < trx_needed_burn_sun:
                print(
                    "ABORT: insufficient staked energy (%d < %d) and TRX balance (%d sun < %d sun). "
                    "Rent >=%d energy first or fund TRX for burn."
                    % (available_energy, energy_used, trx_sun, trx_needed_burn_sun, energy_used),
                    file=sys.stderr,
                )
                return 2

        # build a fresh unsigned transaction with fee_limit via triggersmartcontract
        fee_limit = int(os.environ.get("FEE_LIMIT_SUN", str(FEE_LIMIT_DEFAULT)))
        if fee_limit < 0 or fee_limit > 15_000_000_000:
            print("ABORT: FEE_LIMIT_SUN outside protocol range [0, 15,000,000,000]", file=sys.stderr)
            return 2
        built = node(
            rpc,
            "/wallet/triggersmartcontract",
            {
                "owner_address": owner,
                "contract_address": MULTISENDER,
                "function_selector": SELECTOR,
                "parameter": sim_args,
                "fee_limit": fee_limit,
                "call_value": 0,
                "visible": True,
            },
        )
        btx = built.get("transaction") or {}
        if not btx.get("raw_data_hex") or not btx.get("txID"):
            print("ABORT: node did not return trigger transaction: %s" % json.dumps(built)[:300], file=sys.stderr)
            return 2
        if hashlib.sha256(bytes.fromhex(btx["raw_data_hex"])).hexdigest() != btx["txID"]:
            print("ABORT: built txID mismatch", file=sys.stderr)
            return 2

        # sign locally with env key only (never printed)
        from eth_keys import keys

        pk = keys.PrivateKey(bytes.fromhex(secret_clean))
        msg_hash = bytes.fromhex(btx["txID"])
        sig = pk.sign_msg_hash(msg_hash)
        v = sig.v - 27 if sig.v >= 27 else sig.v
        sig_bytes = sig.r.to_bytes(32, "big") + sig.s.to_bytes(32, "big") + bytes([v])
        signed = {
            "txID": btx["txID"],
            "raw_data": btx["raw_data"],
            "raw_data_hex": btx["raw_data_hex"],
            "visible": btx.get("visible", True),
            "signature": [sig_bytes.hex()],
        }
        if int(signed["raw_data"].get("fee_limit", 0)) > fee_limit:
            print("ABORT: node fee_limit exceeds FEE_LIMIT_SUN", file=sys.stderr)
            return 2
        resp = node(rpc, "/wallet/broadcasttransaction", signed)
        plan["fee_limit_sun"] = fee_limit
        plan["broadcast_txID"] = btx["txID"]
        plan["broadcast"] = True
        plan["broadcast_response"] = resp
        print(json.dumps(plan, indent=1))
        if not resp.get("result"):
            print("BROADCAST FAILED: %s" % json.dumps(resp), file=sys.stderr)
            return 3
        return 0

    print(json.dumps(plan, indent=1))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
