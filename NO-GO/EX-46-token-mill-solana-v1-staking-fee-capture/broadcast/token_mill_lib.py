#!/usr/bin/env python3
"""Read-only Solana helpers for Token Mill V1 pending-staking-fee capture (EX-46)."""
import base64
import hashlib
import json
import os
import struct
import time
import urllib.request

from solders.hash import Hash
from solders.instruction import AccountMeta, Instruction
from solders.message import Message
from solders.pubkey import Pubkey

DEFAULT_RPCS = ["https://api.mainnet-beta.solana.com", "https://solana-rpc.publicnode.com"]


def rpc_urls():
    env = os.environ.get("SOLANA_RPC_URL")
    if env:
        return [env]
    return list(DEFAULT_RPCS)


def rpc(method, params):
    urls = rpc_urls()
    last = None
    for attempt in range(8):
        url = urls[attempt % len(urls)]
        req = urllib.request.Request(
            url,
            data=json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode(),
            headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"},
        )
        try:
            res = json.load(urllib.request.urlopen(req, timeout=60))
            if "error" in res and res["error"].get("code") in (429, -32005):
                raise RuntimeError(res["error"])
            return res
        except Exception as e:  # noqa: BLE001
            last = e
            time.sleep(0.8)
    raise last


def pk(s):
    return Pubkey.from_string(s)


ATA_PROG = pk("ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL")
TOKEN_PROG = pk("TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA")
TOKEN22 = pk("TokenzQdBNbLqP5VEhdkAS6EPFLC1PHnBqCXEpPxuEb")
SYSTEM_PROG = pk("11111111111111111111111111111111")
WSOL = pk("So11111111111111111111111111111111111111112")
V1_PROG = pk("JoeaRXgtME3jAoz5WuFXGEndfv4NPH9nBxsLq44hk9J")
V1_CFG = pk("EVEVHBNUQ1gVG3LEMuJJov563CghdPdBB5nXNDHpHEA1")
V1_PROTOCOL_OWNER = pk("CTCLCutCXYxGFdCCEg9o4s8bXC4LAiyvnuYuuMY9ycWD")
V1_EV = Pubkey.find_program_address([b"__event_authority"], V1_PROG)[0]
V1_PROGRAMDATA = "6zsGWJiR7AB2Fvb3WB2GpY6UVQLy5p4UCo34fprSiuTk"
V1_ELF_SHA256 = "c83bab75bf6c8665cf549a2bd0f35c18a993e5027590834e4a92a2eb2c0a3b21"

# Rent-exempt sizes (live values also fetched by the scripts; these are fallback assertions).
MARKET_STAKING_SIZE = 72
STAKE_POSITION_SIZE = 112
TOKEN_ACCOUNT_SIZE = 165
TX_BASE_FEE_DEFAULT = 5000
COMPUTE_BUDGET_PROG = pk("ComputeBudget111111111111111111111111111111")


def set_compute_unit_limit(units):
    return ix(COMPUTE_BUDGET_PROG, [], bytes([2]) + struct.pack("<I", units))


def set_compute_unit_price(micro_lamports):
    return ix(COMPUTE_BUDGET_PROG, [], bytes([3]) + struct.pack("<Q", micro_lamports))


def ata(owner, mint, program=TOKEN_PROG):
    return Pubkey.find_program_address([bytes(owner), bytes(program), bytes(mint)], ATA_PROG)[0]


def pda(seeds, program):
    return Pubkey.find_program_address(seeds, program)[0]


def ix(program, metas, data):
    return Instruction(program, data, [AccountMeta(k, is_signer=s, is_writable=w) for k, s, w in metas])


def ata_create_idempotent(payer, owner, mint, program=TOKEN_PROG):
    a = ata(owner, mint, program)
    metas = [
        (payer, True, True),
        (a, False, True),
        (owner, False, False),
        (mint, False, False),
        (SYSTEM_PROG, False, False),
        (program, False, False),
    ]
    return a, ix(ATA_PROG, metas, b"\x01")  # CreateIdempotent


def sys_transfer(frm, to, lamports):
    return ix(SYSTEM_PROG, [(frm, True, True), (to, False, True)], struct.pack("<IQ", 2, lamports))


def sync_native(a):
    return ix(TOKEN_PROG, [(a, False, True)], bytes([17]))


def decode_amount(acct):
    if acct is None:
        return None
    d = base64.b64decode(acct["data"][0])
    return struct.unpack("<Q", d[64:72])[0] if len(d) >= 72 else None


def decode_market(data):
    d = base64.b64decode(data) if isinstance(data, str) else data
    if len(d) < 368:
        raise ValueError(f"bad Market account length {len(d)}")
    return {
        "base_mint": pk(str(Pubkey.from_bytes(d[72:104]))),
        "quote_mint": pk(str(Pubkey.from_bytes(d[104:136]))),
        "staking_share_bps": struct.unpack("<H", d[336:338])[0],
        "creator_share_bps": struct.unpack("<H", d[338:340])[0],
        "pending_staking_fees": struct.unpack("<Q", d[344:352])[0],
        "pending_creator_fees": struct.unpack("<Q", d[352:360])[0],
    }


def decode_staking(data):
    d = base64.b64decode(data) if isinstance(data, str) else data
    return {
        "market": str(Pubkey.from_bytes(d[8:40])),
        "amount_staked": struct.unpack("<Q", d[40:48])[0],
        "total_amount_vested": struct.unpack("<Q", d[48:56])[0],
        "acc_reward_amount_per_share": int.from_bytes(d[56:72], "little"),
    }


def swap_ix(market, base, base_prog, mb, mq, ub, uq, protq, user, swap_type, amount_type, amount, threshold):
    data = (
        bytes([248, 198, 158, 145, 225, 117, 135, 200])
        + bytes([swap_type, amount_type])
        + struct.pack("<QQ", amount, threshold)
    )
    metas = [
        (V1_CFG, False, False),
        (market, False, True),
        (base, False, False),
        (WSOL, False, False),
        (mb, False, True),
        (mq, False, True),
        (ub, False, True),
        (uq, False, True),
        (protq, False, True),
        (V1_PROG, False, False),
        (user, True, False),
        (base_prog, False, False),
        (TOKEN_PROG, False, False),
        (V1_EV, False, False),
        (V1_PROG, False, False),
    ]
    return ix(V1_PROG, metas, data)


def ins(disc, accounts, data=b""):
    return ix(V1_PROG, [(a, s, w) for a, s, w in accounts], bytes(disc) + data)


def simulate(ixs, extra, user):
    bh = rpc("getLatestBlockhash", [{"commitment": "confirmed"}])["result"]["value"]["blockhash"]
    msg = Message.new_with_blockhash(ixs, user, Hash.from_string(bh))
    n = msg.header.num_required_signatures
    raw = bytes([n]) + b"\0" * 64 * n + bytes(msg)
    cfg = {
        "sigVerify": False,
        "replaceRecentBlockhash": True,
        "commitment": "confirmed",
        "encoding": "base64",
        "accounts": {"encoding": "base64", "addresses": [str(a) for a in extra]},
    }
    res = rpc("simulateTransaction", [base64.b64encode(raw).decode(), cfg])
    val = res.get("result", {}).get("value", {})
    val["_message_base64"] = base64.b64encode(bytes(msg)).decode()
    return val


def fetch_rents():
    return {
        "staking_72": rpc("getMinimumBalanceForRentExemption", [MARKET_STAKING_SIZE])["result"],
        "position_112": rpc("getMinimumBalanceForRentExemption", [STAKE_POSITION_SIZE])["result"],
        "ata_165": rpc("getMinimumBalanceForRentExemption", [TOKEN_ACCOUNT_SIZE])["result"],
    }


def prepare_capture(
    mkt_str,
    user,
    wrap=1_000_000,
    buy_amt=1,
    extra_claim=False,
    staking_exists_override=None,
    do_claim=True,
    compute_unit_limit=400_000,
    compute_unit_price=0,
):
    """Build and simulate the full V1 first-staker capture transaction for one market.

    No transaction is sent. Returns a dict with instructions, simulation result and economics.
    """
    mkt = pk(mkt_str)
    acct_res = rpc("getAccountInfo", [mkt_str, {"encoding": "base64"}])["result"]["value"]
    if acct_res is None:
        return {"market": mkt_str, "error": "market account not found"}
    if acct_res["owner"] != str(V1_PROG):
        return {"market": mkt_str, "error": f"market owner is {acct_res['owner']}"}
    md = decode_market(acct_res["data"][0])
    if md["quote_mint"] != WSOL:
        return {"market": mkt_str, "error": f"quote mint is not WSOL: {md['quote_mint']}"}
    base = md["base_mint"]
    mint_info = rpc("getAccountInfo", [str(base), {"encoding": "base64"}])["result"]["value"]
    if mint_info is None:
        return {"market": mkt_str, "error": "base mint not found"}
    base_prog = pk(mint_info["owner"])
    if base_prog not in (TOKEN_PROG, TOKEN22):
        return {"market": mkt_str, "error": f"unexpected base token program {base_prog}"}

    pending_before = md["pending_staking_fees"]
    staking_acc = pda([b"market_staking", bytes(mkt)], V1_PROG)
    pos = pda([b"stake_position", bytes(mkt), bytes(user)], V1_PROG)
    sx_res = rpc("getAccountInfo", [str(staking_acc), {"encoding": "base64"}])["result"]["value"]
    staking_exists = sx_res is not None
    if staking_exists_override is not None:
        staking_exists = staking_exists_override
    fresh = True
    staking_state = None
    if sx_res is not None:
        staking_state = decode_staking(sx_res["data"][0])
        fresh = (
            staking_state["amount_staked"] == 0
            and staking_state["total_amount_vested"] == 0
            and staking_state["acc_reward_amount_per_share"] == 0
        )

    ub, ix_ub = ata_create_idempotent(user, user, base, base_prog)
    uq, ix_uq = ata_create_idempotent(user, user, WSOL, TOKEN_PROG)
    mb = ata(mkt, base, base_prog)
    mq = ata(mkt, WSOL, TOKEN_PROG)
    protq = ata(V1_PROTOCOL_OWNER, WSOL, TOKEN_PROG)

    pre = [ix_ub, ix_uq, sys_transfer(user, uq, wrap), sync_native(uq)]
    buy = swap_ix(mkt, base, base_prog, mb, mq, ub, uq, protq, user, 0, 0, buy_amt, 0)
    r0 = simulate(pre + [buy], [ub, uq, mb, mq, protq], user)
    if r0.get("err") is not None:
        return {
            "market": mkt_str,
            "error": f"buy simulation failed: {r0.get('err')}",
            "logs": r0.get("logs", [])[-6:],
        }
    base_out = decode_amount(r0["accounts"][0])
    if not base_out:
        return {"market": mkt_str, "error": "zero base_out from 1-lamport buy"}

    cb = [set_compute_unit_limit(compute_unit_limit)]
    if compute_unit_price > 0:
        cb.append(set_compute_unit_price(compute_unit_price))
    ixs = cb + pre + [buy]
    if not staking_exists:
        ixs.append(
            ins(
                [184, 219, 61, 66, 140, 212, 112, 133],  # create_staking
                [(mkt, False, False), (staking_acc, False, True), (user, True, True), (SYSTEM_PROG, False, False)],
            )
        )
    ixs.append(
        ins(
            [92, 168, 96, 133, 102, 121, 86, 138],  # create_stake_position
            [(mkt, False, False), (pos, False, True), (user, True, True), (SYSTEM_PROG, False, False)],
        )
    )
    ixs.append(
        ins(
            [242, 35, 198, 137, 82, 225, 242, 182],  # deposit(amount)
            [
                (mkt, False, True),
                (staking_acc, False, True),
                (pos, False, True),
                (base, False, False),
                (mb, False, True),
                (ub, False, True),
                (user, True, False),
                (base_prog, False, False),
                (V1_EV, False, False),
                (V1_PROG, False, False),
            ],
            struct.pack("<Q", base_out),
        )
    )
    claim_ix = ins(
        [229, 141, 170, 69, 111, 94, 6, 72],  # claim_staking_rewards
        [
            (mkt, False, True),
            (staking_acc, False, True),
            (pos, False, True),
            (WSOL, False, False),
            (mq, False, True),
            (uq, False, True),
            (user, True, False),
            (TOKEN_PROG, False, False),
            (V1_EV, False, False),
            (V1_PROG, False, False),
        ],
    )
    if do_claim:
        ixs.append(claim_ix)
        if extra_claim:
            ixs.append(claim_ix)
    ixs.append(
        ins(
            [183, 18, 70, 156, 148, 109, 161, 34],  # withdraw(amount)
            [
                (mkt, False, True),
                (staking_acc, False, True),
                (pos, False, True),
                (base, False, False),
                (mb, False, True),
                (ub, False, True),
                (user, True, False),
                (base_prog, False, False),
                (V1_EV, False, False),
                (V1_PROG, False, False),
            ],
            struct.pack("<Q", base_out),
        )
    )
    ixs.append(swap_ix(mkt, base, base_prog, mb, mq, ub, uq, protq, user, 1, 0, base_out, 0))

    extra_accounts = [ub, uq, mb, mq, staking_acc, pos, mkt]
    r = simulate(ixs, extra_accounts, user)
    ac = r.get("accounts") or []
    uq_after = decode_amount(ac[1]) if len(ac) > 1 and ac[1] else None
    ub_after = decode_amount(ac[0]) if len(ac) > 0 and ac[0] else None
    pending_after = None
    if len(ac) > 6 and ac[6]:
        try:
            pending_after = decode_market(ac[6]["data"][0])["pending_staking_fees"]
        except Exception:  # noqa: BLE001
            pending_after = None
    gross = (uq_after - wrap) if uq_after is not None else None
    rents = fetch_rents()
    locked_rent = (rents["position_112"] + (0 if staking_exists else rents["staking_72"]))
    tx_fee = TX_BASE_FEE_DEFAULT
    priority_fee = (compute_unit_limit * compute_unit_price + 999_999) // 1_000_000
    net = (gross - locked_rent - tx_fee - priority_fee) if gross is not None else None
    return {
        "market": mkt_str,
        "slot_start": rpc("getSlot", [])["result"],
        "base_mint": str(base),
        "base_token_program": str(base_prog),
        "quote_mint": str(WSOL),
        "market_quote_ata": str(mq),
        "pending_staking_fees_before_lamports": pending_before,
        "pending_staking_fees_after_lamports": pending_after,
        "staking_pda": str(staking_acc),
        "position_pda": str(pos),
        "staking_account_exists_before": staking_exists,
        "staking_account_state_before": staking_state,
        "fresh_capturable_state": fresh,
        "user": str(user),
        "wrap_lamports": wrap,
        "buy_lamports": buy_amt,
        "base_out_raw": base_out,
        "simulation_err": r.get("err"),
        "user_wsol_after_lamports": uq_after,
        "user_base_after_raw": ub_after,
        "gross_lamports_before_rent_and_fee": gross,
        "locked_rent_lamports": locked_rent,
        "rents_live": rents,
        "tx_base_fee_lamports": tx_fee,
        "compute_unit_limit": compute_unit_limit,
        "compute_unit_price_micro_lamports": compute_unit_price,
        "priority_fee_lamports": priority_fee,
        "units_consumed": r.get("unitsConsumed"),
        "message_bytes": len(base64.b64decode(r.get("_message_base64", ""))),
        "tx_wire_bytes_estimate": len(base64.b64decode(r.get("_message_base64", ""))) + 65,
        "net_lamports_after_unrecoverable_rent_and_fee": net,
        "logs_tail": r.get("logs", [])[-6:],
        "_ixs": ixs,
        "_extra_accounts": extra_accounts,
        "_message_base64": r.get("_message_base64"),
    }


def strip_private(obj):
    """Remove internal instruction objects before JSON serialization."""
    return {k: v for k, v in obj.items() if not k.startswith("_")}
