#!/usr/bin/env python3
"""EX-344 EclipseFi staking Unlock-repeat execution helper (Neutron, neutron-1).

SAFE BY DEFAULT: every mode is DRY-RUN unless BOTH `--broadcast` is passed AND
the environment variable CONFIRM_BROADCAST=YES is set. Keys are read only from
MNEMONIC / PRIVATE_KEY env vars and are never printed or written. Dry-run never
signs: it builds a dummy-signature transaction and calls the public REST
/cosmos/tx/v1beta1/simulate endpoint (state is not persisted).

Modes:
  check                 verify chain, codehash, pause, balances, state
  buy                   swap ATOM -> ECLIP on Astroport (target ECLIP amount)
  stake-lock            stake ECLIP and lock tier 4 (starts accrual clock)
  bond                  bond the tier-4 vault (creates bonded vault; then Unlock repeats rewards)
  unlock                wait until deadline, then send batched Unlock {} messages
  status                show account ECLIP, staker info, contract balance
  exit-info             print the profit-exit route (ECLIP -> ATOM -> Osmosis USDC -> CCTP)

Environment (names only):
  NEUTRON_LCD_URL   default https://neutron-api.polkachu.com
  MNEMONIC | PRIVATE_KEY (broadcast only; dry-run may use SENDER)
  SENDER            bech32 address used for dry-run when no key is set
  CONFIRM_BROADCAST must equal YES together with --broadcast
"""
import argparse, base64, json, os, sys, time, urllib.parse, urllib.request

LCD_DEFAULT = "https://neutron-api.polkachu.com"
CHAIN_ID = "neutron-1"
STAKING = "neutron19q93n64nyet24ynvw04qjqmejffkmyxakdvl08sf3n3yeyr92lrs2makhx"
ECLIP = "factory/neutron10sr06r3qkhn7xzpw3339wuj77hu06mzna6uht0/eclip"
ATOM = "ibc/C4CFF46FD6DE35CA4CF4CE031E643C8FDC9BA4B99AE598E9B0ED98FE3A2319F9"
POOL = "neutron1vxfnhwxdpr8gq3e5vkkcq5hsdhagk289458z8m77hgrx3tha252s25j6p4"
ROUTER = "neutron1xuh7nqt486gkvkxdwt773fzs5uptxy0ylzehm3spq7rx8r2kaspqzu0hv6"
CODE_ID = "3076"
CODE_HASH = "F9039F712F211439876069BF486622E5207DD2C1E410B9F8303D7AF3960D3B25"

def env(name, default=None):
    v = os.environ.get(name)
    return default if v in (None, "") else v

def lcd_base():
    return env("NEUTRON_LCD_URL", LCD_DEFAULT).rstrip("/")

def http_get(path, timeout=40):
    req = urllib.request.Request(lcd_base() + path, headers={"User-Agent": "ex344-neutral-script/1.0"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode())

def http_post(path, body, timeout=180):
    data = json.dumps(body).encode()
    req = urllib.request.Request(lcd_base() + path, data=data, headers={"Content-Type": "application/json", "User-Agent": "ex344-neutral-script/1.0"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode())

def sq(contract, query):
    b = base64.b64encode(json.dumps(query, separators=(",", ":")).encode()).decode()
    return http_get(f"/cosmwasm/wasm/v1/contract/{contract}/smart/{b}")["data"]

def account_info(addr):
    j = http_get(f"/cosmos/auth/v1beta1/accounts/{addr}")
    a = j.get("account", {})
    if "value" in a:
        a = a["value"]
    return int(a.get("account_number", 0)), int(a.get("sequence", 0))

def bank_balance(addr, denom):
    j = http_get(f"/cosmos/bank/v1beta1/balances/{addr}")
    for b in j.get("balances", []):
        if b["denom"] == denom:
            return int(b["amount"])
    return 0

def latest_block():
    j = http_get("/cosmos/base/tendermint/v1beta1/blocks/latest")
    h = j["block"]["header"]
    return int(h["height"]), h["time"], h["chain_id"]

# ---------- minimal protobuf encoder for unsigned/dummy-signature simulation ----------
def varint(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            break
    return bytes(out)

def fb(num, b):
    if isinstance(b, str):
        b = b.encode()
    return varint((num << 3) | 2) + varint(len(b)) + b

def fv(num, n):
    return varint((num << 3) | 0) + varint(n)

def any_msg(type_url, value):
    return fb(1, type_url) + fb(2, value)

def coin(denom, amount):
    return fb(1, denom) + fb(2, str(amount))

def msg_execute(sender, contract, msg_obj, funds=None):
    v = fb(1, sender) + fb(2, contract) + fb(3, json.dumps(msg_obj, separators=(",", ":")))
    if funds is not None:
        v += fb(5, funds)
    return any_msg("/cosmwasm.wasm.v1.MsgExecuteContract", v)

def encode_tx_dummy(sender, msgs, seq, fee_denom="untrn", fee_amount=100000, gas_limit=100_000_000):
    body = b"".join(fb(1, m) for m in msgs)
    fee = fb(1, fb(1, fee_denom) + fb(2, str(fee_amount))) + fv(2, gas_limit)
    pk = any_msg("/cosmos.crypto.secp256k1.PubKey", fb(1, b"\x02" + b"\x01" * 32))
    signer = fb(1, pk) + fb(2, fb(1, fv(1, 1))) + fv(3, seq)
    auth = fb(1, signer) + fb(2, fee)
    tx = fb(1, body) + fb(2, auth) + fb(3, bytes(64))
    return base64.b64encode(tx).decode()

def simulate_dummy(sender, msgs, gas_limit=None, fee_amount=None, gas_price=0.0065):
    if gas_limit is None:
        gas_limit = 120000 + len(msgs) * 800000
    if fee_amount is None:
        fee_amount = max(5000, int(gas_limit * gas_price))
    _, seq = account_info(sender)
    txb64 = encode_tx_dummy(sender, msgs, seq, fee_amount=fee_amount, gas_limit=gas_limit)
    j = http_post("/cosmos/tx/v1beta1/simulate", {"tx_bytes": txb64}, timeout=300)
    return {"gas_limit": gas_limit, "fee_untrn": fee_amount, "response": j}

# ---------- broadcast path (requires explicit flag + env confirmation + key from env) ----------
def get_wallet():
    """Returns (wallet, bech32_addr). Reads key ONLY from env; never logs it."""
    from cosmpy.aerial.wallet import LocalWallet
    from cosmpy.crypto.keypairs import PrivateKey
    mnem = env("MNEMONIC")
    pk = env("PRIVATE_KEY")
    if mnem:
        w = LocalWallet.from_mnemonic(mnem, prefix="neutron")
    elif pk:
        raw = pk[2:] if pk.startswith("0x") else pk
        w = LocalWallet(PrivateKey(bytes.fromhex(raw)), prefix="neutron")
    else:
        raise SystemExit("BROADCAST requires MNEMONIC or PRIVATE_KEY in env")
    return w, str(w.address())

def broadcast_msgs(wallet, sender, msgs, gas_limit=None, gas_price=0.0065, memo=""):
    from cosmpy.aerial.tx import Transaction, SigningCfg, TxFee
    from cosmpy.aerial.contract import create_cosmwasm_execute_msg  # noqa: F401 (documents msg type)
    if gas_limit is None:
        gas_limit = 120000 + len(msgs) * 800000
    fee_amount = max(5000, int(gas_limit * gas_price))
    acct_num, seq = account_info(sender)
    tx = Transaction()
    for m in msgs:
        tx.add_message(m)
    tx.seal(SigningCfg.direct(wallet.public_key(), seq), fee=TxFee(f"{fee_amount}untrn", gas_limit), memo=memo)
    tx.sign(wallet.signer(), CHAIN_ID, acct_num)
    tx.complete()
    raw = tx.tx.SerializeToString()
    j = http_post("/cosmos/tx/v1beta1/txs", {"tx_bytes": base64.b64encode(raw).decode(), "mode": "BROADCAST_MODE_SYNC"}, timeout=120)
    txresp = j.get("tx_response", {})
    if txresp.get("code", 1) != 0:
        raise RuntimeError(f"broadcast failed code={txresp.get('code')} log={txresp.get('raw_log','')[:400]}")
    return txresp.get("txhash")

def exec_msg_cosmpy(sender, contract, msg_obj, funds=None):
    from cosmpy.aerial.contract import create_cosmwasm_execute_msg
    return create_cosmwasm_execute_msg(sender, contract, msg_obj, funds=funds)

# ---------- modes ----------
def require_sender(for_broadcast=False):
    if for_broadcast:
        w, addr = get_wallet()
        return w, addr
    addr = env("SENDER")
    if not addr:
        # derive address from key if present without signing
        if env("MNEMONIC") or env("PRIVATE_KEY"):
            w, addr = get_wallet()
        else:
            raise SystemExit("Set SENDER=<your neutron1... address> for dry-run, or MNEMONIC/PRIVATE_KEY")
    return None, addr

def mode_check(args):
    h, t, cid = latest_block()
    assert cid == CHAIN_ID, f"wrong chain id {cid}"
    ci = http_get(f"/cosmwasm/wasm/v1/contract/{STAKING}")["contract_info"]
    code = http_get(f"/cosmwasm/wasm/v1/code/{CODE_ID}")["code_info"]
    assert ci["code_id"] == CODE_ID, f"unexpected code_id {ci['code_id']}"
    assert code["data_hash"].upper() == CODE_HASH, "wasm codehash mismatch"
    paused = sq(STAKING, {"query_pause_state": {}})
    assert paused is False, f"contract paused={paused}"
    bal = bank_balance(STAKING, ECLIP)
    state = sq(STAKING, {"query_state": {}})
    cfg = sq(STAKING, {"query_config": {}})
    print(json.dumps({
        "chain_id": cid, "block": h, "time": t, "contract": STAKING, "code_id": ci["code_id"],
        "code_hash": code["data_hash"], "paused": paused,
        "contract_eclip_balance": bal, "internal_principal": int(state["stake_state"]["total_bond_amount"]) + sum(int(x["total_bond_amount"]) for x in state["lock_states"]),
        "surplus": bal - (int(state["stake_state"]["total_bond_amount"]) + sum(int(x["total_bond_amount"]) for x in state["lock_states"])),
        "eclip_per_second": cfg["eclip_per_second"], "lock_schedule": cfg["lock_schedule"]
    }, indent=1))

def mode_status(args):
    _, addr = require_sender()
    h, t, cid = latest_block()
    eclip_bal = bank_balance(addr, ECLIP)
    untrn_bal = bank_balance(addr, "untrn")
    info = sq(STAKING, {"query_staker_info": {"staker": addr}})
    bonded = sq(STAKING, {"query_bonded_vault_creation_date": {"user": addr}})
    contract_bal = bank_balance(STAKING, ECLIP)
    print(json.dumps({"block": h, "time": t, "sender": addr, "eclip": eclip_bal, "untrn": untrn_bal,
                      "bonded_vault_creation_date": bonded, "contract_eclip_balance": contract_bal,
                      "staker_info": info}, indent=1))

def quote_buy_eclip(desired_eclip_base):
    d = sq(POOL, {"reverse_simulation": {"ask_asset": {"info": {"native_token": {"denom": ECLIP}}, "amount": str(desired_eclip_base)}}})
    return int(d["offer_amount"])

def mode_buy(args):
    w, addr = require_sender(for_broadcast=args.broadcast)
    qty = int(args.qty * 1_000_000)
    need_atom = quote_buy_eclip(qty)
    atom_bal = bank_balance(addr, ATOM)
    print(json.dumps({"mode": "buy", "sender": addr, "want_eclip": qty, "quote_atom_needed": need_atom, "atom_balance": atom_bal, "broadcast": args.broadcast}, indent=1))
    if atom_bal < need_atom:
        raise SystemExit("insufficient ATOM balance")
    swap_msg = {"execute_swap_operations": {
        "operations": [{"pool_swap": {"pool_addr": POOL,
            "offer_asset_info": {"native_token": {"denom": ATOM}},
            "ask_asset_info": {"native_token": {"denom": ECLIP}}}}],
        "minimum_receive": str(int(qty * 0.97)), "to": addr}}
    if not args.broadcast:
        msgs = [msg_execute(addr, ROUTER, swap_msg, coin(ATOM, need_atom))]
        res = simulate_dummy(addr, msgs)
        print("SIMULATE", "ok" if "result" in res["response"] else "error", (res["response"].get("gas_info") or {}).get("gas_used"), "code", res["response"].get("code", 0), str(res["response"])[:300])
        return
    msg = exec_msg_cosmpy(addr, ROUTER, swap_msg, funds=f"{need_atom}{ATOM}")
    print("broadcast tx:", broadcast_msgs(w, addr, [msg]))

def mode_stake_lock(args):
    w, addr = require_sender(for_broadcast=args.broadcast)
    qty = int(args.qty * 1_000_000)
    eclip_bal = bank_balance(addr, ECLIP)
    if eclip_bal < qty:
        raise SystemExit(f"insufficient ECLIP: have {eclip_bal}, need {qty}")
    msgs_obj = [(STAKING, {"stake": {}}, coin(ECLIP, qty)), (STAKING, {"lock": {"amount": str(qty), "lock_tier": 4}}, None)]
    print(json.dumps({"mode": "stake-lock", "sender": addr, "amount_base": qty, "broadcast": args.broadcast}, indent=1))
    if not args.broadcast:
        msgs = [msg_execute(addr, c, m, f) for c, m, f in msgs_obj]
        res = simulate_dummy(addr, msgs)
        print("SIMULATE status", res["response"].get("code", 0), "gas", (res["response"].get("gas_info") or {}).get("gas_used"))
        return
    msgs = [exec_msg_cosmpy(addr, c, m, funds=(f"{qty}{ECLIP}" if f else None)) for c, m, f in msgs_obj]
    print("broadcast tx:", broadcast_msgs(w, addr, msgs))

def mode_bond(args):
    w, addr = require_sender(for_broadcast=args.broadcast)
    info = sq(STAKING, {"query_staker_info": {"staker": addr}})
    bonded = sq(STAKING, {"query_bonded_vault_creation_date": {"user": addr}})
    t4 = []
    for li in info.get("locker_infos") or []:
        if li.get("lock_tier") == 4:
            t4 = li.get("vaults") or []
    if bonded:
        print(json.dumps({"mode": "bond", "sender": addr, "already_bonded_at": bonded}, indent=1))
        return
    if not t4:
        raise SystemExit("no tier-4 locking vault found; run stake-lock first")
    dates = [int(v["creation_date"]) for v in t4]
    print(json.dumps({"mode": "bond", "sender": addr, "vault_creation_dates": dates, "broadcast": args.broadcast}, indent=1))
    msg_obj = {"bond": {"vault_creation_date_list": dates}}
    if not args.broadcast:
        msgs = [msg_execute(addr, STAKING, msg_obj)]
        res = simulate_dummy(addr, msgs)
        print("SIMULATE status", res["response"].get("code", 0), "gas", (res["response"].get("gas_info") or {}).get("gas_used"))
        return
    print("broadcast tx:", broadcast_msgs(w, addr, [exec_msg_cosmpy(addr, STAKING, msg_obj)]))

def mode_unlock(args):
    w, addr = require_sender(for_broadcast=args.broadcast)
    target = int(args.target_eclip * 1_000_000)
    start_bal = bank_balance(addr, ECLIP)
    bonded = sq(STAKING, {"query_bonded_vault_creation_date": {"user": addr}})
    if not bonded:
        raise SystemExit("no bonded vault for sender; run bond first")
    contract_bal = bank_balance(STAKING, ECLIP)
    print(json.dumps({"mode": "unlock", "sender": addr, "bonded_at": bonded, "start_eclip": start_bal,
                      "target_gain_eclip": target, "contract_balance": contract_bal,
                      "messages_per_tx": args.messages_per_tx, "broadcast": args.broadcast}, indent=1))
    if not args.broadcast:
        n = min(args.sim_messages, args.messages_per_tx)
        msgs = [msg_execute(addr, STAKING, {"unlock": {}}) for _ in range(n)]
        res = simulate_dummy(addr, msgs)
        j = res["response"]
        if "result" in j:
            got = 0
            for ev in j["result"].get("events", []):
                if ev["type"] == "transfer":
                    a = {x["key"]: x["value"] for x in ev["attributes"]}
                    if a.get("recipient") == addr and a.get("amount", "").startswith(tuple("0123456789")):
                        try:
                            got += int(a["amount"].split("factory")[0])
                        except Exception:
                            pass
            print("SIMULATE ok gas_used", j["gas_info"]["gas_used"], "recipient_eclip_base", got, "per_msg", got // max(1, n))
        else:
            print("SIMULATE error", json.dumps(j)[:1000])
        return
    # Actual broadcast: loop in batches until target gain or contract balance insufficient
    total_sent = 0
    while True:
        cur = bank_balance(addr, ECLIP)
        if cur - start_bal >= target:
            print("target reached", cur - start_bal)
            break
        cbal = bank_balance(STAKING, ECLIP)
        if cbal < 1_000_000:
            print("contract balance exhausted", cbal)
            break
        msgs = [exec_msg_cosmpy(addr, STAKING, {"unlock": {}}) for _ in range(args.messages_per_tx)]
        try:
            h = broadcast_msgs(w, addr, msgs, memo="ex344")
            total_sent += len(msgs)
            print("tx", h, "msgs", len(msgs), "total_msgs", total_sent)
        except Exception as e:
            print("batch failed (stopping):", e)
            break
        time.sleep(args.sleep)
    print("final eclip", bank_balance(addr, ECLIP), "gain", bank_balance(addr, ECLIP) - start_bal)

def mode_exit_info(args):
    print(json.dumps({
        "profit_asset": "ECLIP",
        "sell_on_neutron": "Astroport concentrated pool " + POOL + " (ECLIP/ATOM) via router " + ROUTER,
        "then": "IBC ATOM Neutron channel-1 -> Cosmos Hub channel-569 -> Osmosis channel-0 (Hub channel-141), swap ATOM->USDC on Osmosis SQS route (pools 3505/3497), IBC USDC Osmosis channel-750 -> Noble channel-1, CCTP Noble domain 4 -> Ethereum domain 0 -> Ethereum USDC; swap USDC->ETH on Uniswap V3 if desired.",
        "fallbacks": "Neutron USDC.nbl IBC channel-30 -> Noble channel-18 -> CCTP; or CEX ATOM deposit/withdrawal (KYC)."
    }, indent=1))

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["check", "status", "buy", "stake-lock", "bond", "unlock", "exit-info"])
    ap.add_argument("--qty", type=float, default=50000.0, help="ECLIP amount (whole tokens) for buy/stake-lock")
    ap.add_argument("--target-eclip", type=float, default=200000.0, help="net ECLIP reward target for unlock")
    ap.add_argument("--messages-per-tx", type=int, default=200)
    ap.add_argument("--sim-messages", type=int, default=5)
    ap.add_argument("--sleep", type=float, default=1.0)
    ap.add_argument("--broadcast", action="store_true", help="explicitly request broadcast; also requires CONFIRM_BROADCAST=YES")
    args = ap.parse_args()
    if args.broadcast and env("CONFIRM_BROADCAST") != "YES":
        raise SystemExit("Refusing broadcast: set CONFIRM_BROADCAST=YES only after dry-run review")
    fn = {"check": mode_check, "status": mode_status, "buy": mode_buy, "stake-lock": mode_stake_lock,
          "bond": mode_bond, "unlock": mode_unlock, "exit-info": mode_exit_info}[args.mode]
    fn(args)

if __name__ == "__main__":
    main()
