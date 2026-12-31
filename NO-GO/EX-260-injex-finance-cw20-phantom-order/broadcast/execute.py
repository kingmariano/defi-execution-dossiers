#!/usr/bin/env python3
"""EX-260 Injex Finance CW20 phantom-order guarded preflight/broadcast script.

Default is --dry-run: read-only preflight (no key required, nothing signed/broadcast).
--broadcast requires explicit env confirmations and PRIVATE_KEY or MNEMONIC from env.

NO-GO state at pin 198202797: target CW20 contract DOJO balanceOf(limit) == 0.
The deployed CosmWasm code (code id 1082, data_hash 433250C9...2A82B) still contains the
phantom-order path (proven by fresh cosmwasm-vm replay), but there is no live CW20 escrow.
"""
import argparse
import base64
import json
import os
import sys

import requests

LCD_DEFAULT = "https://injective-rest.publicnode.com"
LIMIT = "inj1t6wtlwelwjzej9srwc80u6e7f8mj3j7m0wgqx0"
CODE_ID = 1082
CODE_HASH = "433250C91CAD02896B987F0177D4AED282EC570CE15F44E771B7F461F8A2A82B"
DOJO = "inj1zdj9kqnknztl2xclm5ssv25yre09f8908d4923"
FEE_RAW = "10000000000000000"  # 0.01 INJ
CHAIN_ID = "injective-1"


def get(url, path, params=None, timeout=30):
    r = requests.get(url.rstrip("/") + path, params=params, timeout=timeout)
    r.raise_for_status()
    return r.json()


def smart_query(lcd, contract, msg):
    b = base64.b64encode(json.dumps(msg).encode()).decode()
    d = get(lcd, f"/cosmwasm/wasm/v1/contract/{contract}/smart/{b}")
    return d.get("data")


def preflight(lcd, target_cw20):
    block = get(lcd, "/cosmos/base/tendermint/v1beta1/blocks/latest")
    hdr = block["block"]["header"]
    chain_id = hdr["chain_id"]
    cinfo = get(lcd, f"/cosmwasm/wasm/v1/contract/{LIMIT}")
    code = get(lcd, f"/cosmwasm/wasm/v1/code/{CODE_ID}")
    code_hash = code["code_info"]["data_hash"].upper()
    bank = get(lcd, f"/cosmos/bank/v1beta1/balances/{LIMIT}", params={"pagination.limit": 1000})
    inj_raw = 0
    for b in bank.get("balances", []):
        if b["denom"] == "inj":
            inj_raw = int(b["amount"])
    balance_data = smart_query(lcd, target_cw20, {"balance": {"address": LIMIT}})
    cw20_balance = int(balance_data["balance"]) if balance_data else 0
    # Page through contract state to compute next order id and count open CW20 orders.
    models = []
    key = None
    while True:
        p = {"pagination.limit": 1000}
        if key:
            p["pagination.key"] = key
        st = get(lcd, f"/cosmwasm/wasm/v1/contract/{LIMIT}/state", params=p)
        models.extend(st.get("models", []))
        key = st.get("pagination", {}).get("next_key")
        if not key:
            break
    max_order_id = 0
    order_count = 0
    for m in models:
        rawk = bytes.fromhex(m["key"])
        if rawk[:8] == b"\x00\x06orders":
            order_count += 1
            oid = int.from_bytes(rawk[8:], "big")
            max_order_id = max(max_order_id, oid)
    return {
        "lcd": lcd,
        "height": int(hdr["height"]),
        "block_time": hdr["time"],
        "chain_id": chain_id,
        "limit_contract": LIMIT,
        "limit_code_id": int(cinfo["contract_info"]["code_id"]),
        "limit_code_hash": code_hash,
        "limit_code_hash_matches_expected": code_hash == CODE_HASH,
        "target_cw20": target_cw20,
        "target_cw20_balance_of_limit_raw": cw20_balance,
        "limit_bank_balances": bank.get("balances", []),
        "limit_inj_balance_raw": inj_raw,
        "order_count": order_count,
        "max_order_id": max_order_id,
        "next_order_id": max_order_id + 1,
        "fee_raw": int(FEE_RAW),
    }


def build_messages(sender, target_cw20, amount_raw, next_order_id):
    inner = base64.b64encode(json.dumps({
        "create_order": {"ask_denom": "inj", "price": "1", "offer_denom": target_cw20}
    }).encode()).decode()
    receive_payload = {
        "receive": {
            "sender": sender,
            "amount": str(amount_raw),
            "msg": inner,
        }
    }
    return [
        {"contract": LIMIT, "msg": {"pay_fee": {}}, "funds": [{"denom": "inj", "amount": FEE_RAW}]},
        {"contract": LIMIT, "msg": receive_payload, "funds": []},
        {"contract": LIMIT, "msg": {"cancel_order": {"id": str(next_order_id)}}, "funds": []},
    ]


def broadcast(lcd, target_cw20, pf):
    from cosmpy.aerial.client import LedgerClient, NetworkConfig
    from cosmpy.aerial.tx import SigningCfg, Transaction, TxFee
    from cosmpy.aerial.wallet import LocalWallet
    from cosmpy.crypto.keypairs import PrivateKey
    from cosmpy.protos.cosmwasm.wasm.v1.tx_pb2 import MsgExecuteContract
    from cosmpy.protos.cosmos.base.v1beta1.coin_pb2 import Coin

    if pf["target_cw20_balance_of_limit_raw"] <= 0:
        raise SystemExit("ABORT: target CW20 balance is 0 at preflight; refusing to spend 0.01 INJ fee")
    if pf["chain_id"] != CHAIN_ID:
        raise SystemExit(f"ABORT: chain_id {pf['chain_id']} != {CHAIN_ID}")
    if not pf["limit_code_hash_matches_expected"]:
        raise SystemExit("ABORT: limit code hash mismatch")

    key_hex = os.environ.get("PRIVATE_KEY", "").strip()
    mnemonic = os.environ.get("MNEMONIC", "").strip()
    if key_hex:
        if key_hex.startswith("0x"):
            key_hex = key_hex[2:]
        wallet = LocalWallet(PrivateKey(bytes.fromhex(key_hex)), prefix="inj")
    elif mnemonic:
        wallet = LocalWallet.from_mnemonic(mnemonic, prefix="inj")
    else:
        raise SystemExit("ABORT: set PRIVATE_KEY or MNEMONIC in env for broadcast")

    sender = str(wallet.address())
    msgs = build_messages(sender, target_cw20, pf["target_cw20_balance_of_limit_raw"], pf["next_order_id"])
    tx = Transaction()
    for m in msgs:
        tx.add_message(MsgExecuteContract(
            sender=sender,
            contract=m["contract"],
            msg=json.dumps(m["msg"]).encode(),
            funds=[Coin(denom=f["denom"], amount=f["amount"]) for f in m["funds"]],
        ))
    gas_limit = int(os.environ.get("GAS_LIMIT", "3000000"))
    gas_price = 160_000_000  # Injective minimum gas price (inj per gas)
    fee_amount = str(gas_price * gas_limit)
    cfg = NetworkConfig(
        chain_id=CHAIN_ID,
        fee_minimum_gas_price=gas_price,
        fee_denomination="inj",
        staking_denomination="inj",
        url=lcd,
    )
    client = LedgerClient(cfg)
    account = client.query_account(wallet.address())
    tx.seal(
        SigningCfg.direct(wallet.public_key(), account.sequence),
        fee=TxFee([Coin(denom="inj", amount=fee_amount)], gas_limit),
        memo="EX-260",
    )
    tx.sign(wallet.signer(), CHAIN_ID, account.number)
    tx.complete()
    res = client.broadcast_tx(tx)
    print(f"BROADCAST submitted tx={res.tx_hash} sender={sender} cw20_amount={pf['target_cw20_balance_of_limit_raw']} order_id={pf['next_order_id']}")
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--broadcast", action="store_true")
    args = ap.parse_args()
    if args.broadcast and args.dry_run:
        raise SystemExit("choose one of --dry-run or --broadcast")
    lcd = os.environ.get("INJECTIVE_LCD", LCD_DEFAULT)
    target_cw20 = os.environ.get("TARGET_CW20", DOJO)
    pf = preflight(lcd, target_cw20)
    print(json.dumps(pf, indent=2))
    if pf["target_cw20_balance_of_limit_raw"] == 0:
        print("EX-260 PREFLIGHT RESULT: NO LIVE CW20 ESCROW (target balance 0).")
        print("NO-GO: expected extractable value $0; the historical 1 DOJO was already drained; 0.01 INJ fee is unrecoverable.")
        if args.broadcast:
            raise SystemExit(2)
        print("DRY-RUN complete; no key loaded, nothing signed, nothing broadcast.")
        return
    msgs = build_messages("<SENDER_FROM_ENV_KEY>", target_cw20, pf["target_cw20_balance_of_limit_raw"], pf["next_order_id"])
    print("PLANNED 3-MESSAGE SEQUENCE:", json.dumps(msgs, indent=2))
    if args.dry_run:
        print("DRY-RUN complete; no key loaded, nothing signed, nothing broadcast.")
        return
    if os.environ.get("CONFIRM_BROADCAST") != "YES_I_UNDERSTAND_EX260":
        raise SystemExit("ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX260")
    if os.environ.get("ACKNOWLEDGE_NO_GO") != "YES_I_ACCEPT_ZERO_ESCROW":
        raise SystemExit("ABORT: set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_ZERO_ESCROW")
    broadcast(lcd, target_cw20, pf)


if __name__ == "__main__":
    main()
