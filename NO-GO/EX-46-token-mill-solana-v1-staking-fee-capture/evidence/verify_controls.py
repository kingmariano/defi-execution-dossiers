#!/usr/bin/env python3
"""Fresh live-state verification and independent negative controls for EX-46 (read-only)."""
import base64
import hashlib
import json
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BC = os.path.join(os.path.dirname(HERE), "broadcast")
sys.path.insert(0, BC)
import token_mill_lib as tm  # noqa: E402

USER = tm.pk(os.environ.get("SOLANA_USER_PUBKEY", "2xWN8DxHoeNBzT7XCNnPtdvNFSpARkkqbwsCgmRchiBG"))
TOP = "9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM"
EXISTING_NONEMPTY_ACC = "3VXW9GaPFaHYmCy9gdoqqgogMbMZhtJb661stYo2f5tR"
EXISTING_EMPTY_ACC = "QLsJj31Yv9LtgJB2u6kbL6tNsqZkCawaSgYX9SB9gvV"


def find_zero_pending_fresh_market():
    disc = hashlib.sha256(b"account:Market").digest()[:8]
    alpha = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"

    def b58e(b):
        n = int.from_bytes(b, "big")
        s = ""
        while n:
            n, r = divmod(n, 58)
            s = alpha[r] + s
        return "1" * (len(b) - len(b.lstrip(b"\0"))) + s

    r = tm.rpc(
        "getProgramAccounts",
        [str(tm.V1_PROG), {"encoding": "base64", "filters": [{"memcmp": {"offset": 0, "bytes": b58e(disc)}}]}],
    )
    for item in r.get("result", []):
        d = base64.b64decode(item["account"]["data"][0])
        pending = struct.unpack("<Q", d[344:352])[0]
        if pending != 0:
            continue
        m = item["pubkey"]
        stk = tm.pda([b"market_staking", bytes(tm.pk(m))], tm.V1_PROG)
        sx = tm.rpc("getAccountInfo", [str(stk), {"encoding": "base64"}])["result"]["value"]
        if sx is None:
            return m
    return None


def summarize(name, res, expected_note):
    out = tm.strip_private(res)
    out["control"] = name
    out["expected"] = expected_note
    return out


def main():
    out = {
        "slot_start": tm.rpc("getSlot", [])["result"],
        "epoch": tm.rpc("getEpochInfo", [])["result"],
        "user": str(USER),
        "controls": {},
    }
    # Positive control: top fresh market captures pending fees.
    top = tm.prepare_capture(TOP, USER)
    out["controls"]["positive_top_market"] = summarize("positive_top_market", top, "positive net 1,152,906 lamports")

    # Negative control 1: existing nonzero accumulator market cannot be captured by a new depositor.
    acc = tm.prepare_capture(EXISTING_NONEMPTY_ACC, USER)
    out["controls"]["negative_existing_nonempty_accumulator"] = summarize(
        "negative_existing_nonempty_accumulator", acc, "fresh=false; claim=0 / net<=0"
    )

    # Positive control 2: existing empty accumulator market is still fresh and capturable.
    empty = tm.prepare_capture(EXISTING_EMPTY_ACC, USER)
    out["controls"]["positive_existing_empty_accumulator"] = summarize(
        "positive_existing_empty_accumulator", empty, "fresh=true; net positive (no staking rent)"
    )

    # Negative control 2: zero-pending fresh market yields no profit after rent.
    zp = find_zero_pending_fresh_market()
    if zp:
        z = tm.prepare_capture(zp, USER)
        out["controls"]["negative_zero_pending_fresh_market"] = summarize(
            "negative_zero_pending_fresh_market", z, "pending=0; gross~0 (fees on buy); net<<0"
        )

    # Negative control 3: duplicate claim in same tx does not pay twice.
    dup = tm.prepare_capture(TOP, USER, extra_claim=True)
    out["controls"]["negative_duplicate_claim_no_double_pay"] = summarize(
        "negative_duplicate_claim_no_double_pay", dup, "gross identical to single claim; pending after=0"
    )

    # Negative control 4: plain buy+sell roundtrip on top market returns less than input (no direct curve drain).
    mkt = tm.pk(TOP)
    acct = tm.rpc("getAccountInfo", [TOP, {"encoding": "base64"}])["result"]["value"]
    md = tm.decode_market(acct["data"][0])
    base = md["base_mint"]
    base_prog = tm.pk(tm.rpc("getAccountInfo", [str(base), {"encoding": "base64"}])["result"]["value"]["owner"])
    ub, ix_ub = tm.ata_create_idempotent(USER, USER, base, base_prog)
    uq, ix_uq = tm.ata_create_idempotent(USER, USER, tm.WSOL, tm.TOKEN_PROG)
    mb = tm.ata(mkt, base, base_prog)
    mq = tm.ata(mkt, tm.WSOL, tm.TOKEN_PROG)
    protq = tm.ata(tm.V1_PROTOCOL_OWNER, tm.WSOL, tm.TOKEN_PROG)
    wrap = 2_000_000
    pre = [ix_ub, ix_uq, tm.sys_transfer(USER, uq, wrap), tm.sync_native(uq)]
    buy = tm.swap_ix(mkt, base, base_prog, mb, mq, ub, uq, protq, USER, 0, 0, 100_000, 0)
    r0 = tm.simulate(pre + [buy], [ub, uq, mb, mq], USER)
    base_out = tm.decode_amount(r0["accounts"][0])
    sell = tm.swap_ix(mkt, base, base_prog, mb, mq, ub, uq, protq, USER, 1, 0, base_out, 0)
    r1 = tm.simulate(pre + [buy, sell], [ub, uq, mb, mq], USER)
    final_q = tm.decode_amount(r1["accounts"][1])
    out["controls"]["negative_buy_sell_roundtrip"] = {
        "control": "negative_buy_sell_roundtrip",
        "expected": "final WSOL <= wrap (loss-making); no direct pool drain",
        "market": TOP,
        "quote_in_lamports": 100_000,
        "wrap_lamports": wrap,
        "base_out_raw": base_out,
        "final_wsol_lamports": final_q,
        "profit_lamports": (final_q - wrap) if final_q is not None else None,
        "simulation_err": r1.get("err"),
    }

    out["slot_end"] = tm.rpc("getSlot", [])["result"]
    out["summary"] = {
        "top_net_lamports": top.get("net_lamports_after_unrecoverable_rent_and_fee"),
        "top_gross_lamports": top.get("gross_lamports_before_rent_and_fee"),
        "existing_nonempty_fresh": acc.get("fresh_capturable_state"),
        "existing_nonempty_gross": acc.get("gross_lamports_before_rent_and_fee"),
        "existing_nonempty_net": acc.get("net_lamports_after_unrecoverable_rent_and_fee"),
        "existing_empty_fresh": empty.get("fresh_capturable_state"),
        "existing_empty_net": empty.get("net_lamports_after_unrecoverable_rent_and_fee"),
        "duplicate_claim_gross": dup.get("gross_lamports_before_rent_and_fee"),
        "single_claim_gross": top.get("gross_lamports_before_rent_and_fee"),
    }
    with open(os.path.join(HERE, "negative_controls.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2)
    print(json.dumps(out["summary"], indent=2))
    for k, v in out["controls"].items():
        print(
            k,
            "fresh=", v.get("fresh_capturable_state"),
            "pending=", v.get("pending_staking_fees_before_lamports"),
            "gross=", v.get("gross_lamports_before_rent_and_fee"),
            "net=", v.get("net_lamports_after_unrecoverable_rent_and_fee"),
            "err=", v.get("simulation_err"),
        )


if __name__ == "__main__":
    main()
