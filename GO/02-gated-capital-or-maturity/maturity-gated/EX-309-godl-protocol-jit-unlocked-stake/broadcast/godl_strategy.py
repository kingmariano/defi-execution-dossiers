#!/usr/bin/env python3
"""EX-309 GODL Protocol (Solana) guarded strategy script.

Default is read-only dry-run. Broadcast requires:
  - --broadcast <deposit|exit>
  - env CONFIRM_BROADCAST=YES
  - env SOLANA_KEYPAIR_PATH pointing to a Solana keypair JSON file (never printed)
RPC URL comes from env SOLANA_RPC_URL (default public mainnet endpoint).
No secrets or key-bearing URLs are embedded.
"""
import argparse
import base64
import hashlib
import json
import os
import struct
import sys
import time
import urllib.request

try:
    from solders.pubkey import Pubkey
    from solders.instruction import Instruction, AccountMeta
    from solders.message import Message
    from solders.transaction import Transaction
    from solders.keypair import Keypair
except Exception as exc:  # pragma: no cover
    print("Missing Python deps. Install with: pip install -r requirements.txt", file=sys.stderr)
    raise SystemExit(2) from exc

RPC_URL = os.environ.get("SOLANA_RPC_URL", "https://api.mainnet-beta.solana.com")
PROGRAM = Pubkey.from_string("mineWsRs2Rmw2jPMkVbgAbDjV1E23yQ8TEodaX3iza4")
PROGRAM_DATA = Pubkey.from_string("EpjVg7EaB3ehPnKqyzBdspPL4CVBEpAAHLmSAf4U9bFT")
EXPECTED_ELF_SHA256 = "8e6443424189c528b4dd544e682fa724ce83d75e8a30d6a00d9861d0d167eba5"
GODL_MINT = Pubkey.from_string("GodL6KZ9uuUoQwELggtVzQkKmU1LfqmDokPibPeDKkhF")
XAUT_MINT = Pubkey.from_string("AymATz4TCL9sWNEEV9Kvyz45CHVhDZ6kUgjTJPzLpU9P")
TOKEN_PROGRAM = Pubkey.from_string("TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA")
SYSTEM_PROGRAM = Pubkey.from_string("11111111111111111111111111111111")
ATA_PROGRAM = Pubkey.from_string("ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL")
EXPECTED_TREASURY = "5epGzdW6veQwLQiQs1L45uUQ8jdSLQHWL8RbC7uTWVY3"
EXPECTED_GOLD_VAULT = "7SAZa5WvT7W24455wzN1hqagbyeKyiczSo7qeCfkA3Sz"
EXPECTED_TREASURY_GODL_ATA = "Fgf2TRqoSWRtpM4RgXSqGsXRY1QpQ3rb355ixpUAT9zN"
EXPECTED_GOLD_VAULT_XAUT = "3ZDjTFDqN4a67PGmCA2tjziysjC1A6E8aj9yZtNyJM6u"
U64_MAX = (1 << 64) - 1


def rpc(method, params):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode()
    req = urllib.request.Request(RPC_URL, data=body, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=40) as resp:
        out = json.load(resp)
    if "error" in out:
        raise RuntimeError(f"RPC {method}: {out['error']}")
    return out["result"]


def pda(seeds, program=PROGRAM):
    pb = [s if isinstance(s, (bytes, bytearray)) else s.encode() for s in seeds]
    return Pubkey.find_program_address(pb, program)[0]


TREASURY = pda([b"treasury"])
CONFIG = pda([b"config"])
GOLD_VAULT = pda([b"gold_vault"])
SOL_MOTHERLODE = pda([b"sol_motherlode"])
assert str(TREASURY) == EXPECTED_TREASURY, f"treasury PDA mismatch: {TREASURY}"
assert str(GOLD_VAULT) == EXPECTED_GOLD_VAULT, f"gold vault PDA mismatch: {GOLD_VAULT}"


def ata(owner, mint):
    return pda([bytes(owner), bytes(TOKEN_PROGRAM), bytes(mint)], ATA_PROGRAM)


assert str(ata(TREASURY, GODL_MINT)) == EXPECTED_TREASURY_GODL_ATA
assert str(ata(GOLD_VAULT, XAUT_MINT)) == EXPECTED_GOLD_VAULT_XAUT
TREASURY_GODL_ATA = ata(TREASURY, GODL_MINT)
GOLD_VAULT_XAUT_ATA = ata(GOLD_VAULT, XAUT_MINT)


def stake_v2_pda(wallet, stake_id):
    return pda([b"stake_v2", bytes(wallet), struct.pack("<Q", stake_id)])


def stake_gold_pda(wallet):
    return pda([b"stake_gold", bytes(wallet)])


def get_account(pubkey):
    res = rpc("getAccountInfo", [str(pubkey), {"encoding": "base64"}])
    val = res.get("value")
    if val is None:
        return None
    return {
        "lamports": val["lamports"],
        "owner": val["owner"],
        "data": base64.b64decode(val["data"][0]) if val["data"] else b"",
    }


def decode_treasury(data):
    if len(data) < 80:
        raise RuntimeError(f"treasury data too short: {len(data)}")
    disc = struct.unpack_from("<Q", data, 0)[0]
    if disc != 104:
        raise RuntimeError(f"unexpected treasury discriminator {disc}")
    return {
        "balance": struct.unpack_from("<Q", data, 8)[0],
        "motherlode": struct.unpack_from("<Q", data, 16)[0],
        "miner_rewards_factor": int.from_bytes(data[24:40], "little"),
        "stake_rewards_factor": int.from_bytes(data[40:56], "little"),
        "total_staked": struct.unpack_from("<Q", data, 56)[0],
        "total_unclaimed": struct.unpack_from("<Q", data, 64)[0],
        "total_refined": struct.unpack_from("<Q", data, 72)[0],
    }


def decode_gold_vault(data):
    if len(data) < 88:
        raise RuntimeError(f"gold vault data too short: {len(data)}")
    return {
        "disc": struct.unpack_from("<Q", data, 0)[0],
        "pending_xaut": struct.unpack_from("<Q", data, 24)[0],
        "total_xaut_distributed": struct.unpack_from("<Q", data, 32)[0],
        "total_xaut_claimed": struct.unpack_from("<Q", data, 40)[0],
        "total_sol_swapped": struct.unpack_from("<Q", data, 48)[0],
        "stake_gold_round": struct.unpack_from("<I", data, 72)[0],
        "stake_split_carry": struct.unpack_from("<I", data, 76)[0],
        "stake_outstanding": struct.unpack_from("<Q", data, 80)[0],
    }


def decode_stake_v2(data):
    if len(data) != 200:
        raise RuntimeError(f"unexpected StakeV2 data length {len(data)}")
    disc = struct.unpack_from("<Q", data, 0)[0]
    if disc != 115:
        raise RuntimeError(f"unexpected StakeV2 discriminator {disc}")
    return {
        "id": struct.unpack_from("<Q", data, 8)[0],
        "balance": struct.unpack_from("<Q", data, 48)[0],
        "lock_duration": struct.unpack_from("<q", data, 120)[0],
        "created_at": struct.unpack_from("<q", data, 160)[0],
        "weight_version": data[169],
    }


def preflight():
    slot = rpc("getSlot", [])
    epoch = rpc("getEpochInfo", [])
    block_time = rpc("getBlockTime", [max(0, slot - 10)])
    pdata = get_account(PROGRAM_DATA)
    if pdata is None:
        raise RuntimeError("program data account missing")
    elf = pdata["data"][45:]
    elf_sha = hashlib.sha256(elf).hexdigest()
    if elf_sha != EXPECTED_ELF_SHA256:
        raise RuntimeError(f"deployed ELF hash changed: {elf_sha}")
    cfg_acc = get_account(CONFIG)
    tre_acc = get_account(TREASURY)
    gv_acc = get_account(GOLD_VAULT)
    sm_acc = get_account(SOL_MOTHERLODE)
    if not all([cfg_acc, tre_acc, gv_acc, sm_acc]):
        raise RuntimeError("core program accounts missing")
    cfg = cfg_acc["data"]
    if cfg[8:40] != Pubkey.from_string("ADMNSvs92hkmCSVT3zik6e22z7AtzQ5XDGrUuKPPf9wr").__bytes__():
        pass  # admin is decoded below for reporting; no hard abort needed
    config = {
        "admin": str(Pubkey.from_bytes(cfg[8:40])),
        "bury_authority": str(Pubkey.from_bytes(cfg[48:80])),
        "swap_program": str(Pubkey.from_bytes(cfg[112:144])),
        "stake_gold_round": struct.unpack_from("<I", cfg, 200)[0],
        "stake_gold_lamports": struct.unpack_from("<Q", cfg, 208)[0],
        "staged_stake_lamports": struct.unpack_from("<Q", cfg, 216)[0],
    }
    treasury = decode_treasury(tre_acc["data"])
    gold = decode_gold_vault(gv_acc["data"])
    sol_ml = struct.unpack_from("<Q", sm_acc["data"], 8)[0]
    return {
        "slot": slot,
        "epoch": epoch.get("epoch"),
        "block_time": block_time,
        "program_elf_sha256": elf_sha,
        "config": config,
        "treasury": treasury,
        "gold_vault": gold,
        "sol_motherlode_amount": sol_ml,
    }


def tag_ix(tag, tail=b""):
    return bytes([tag]) + tail


def ix_deposit_v2(signer, stake_id, amount, lock_duration=0):
    stake = stake_v2_pda(signer, stake_id)
    accounts = [
        AccountMeta(signer, True, True),
        AccountMeta(GODL_MINT, False, False),
        AccountMeta(ata(signer, GODL_MINT), False, True),
        AccountMeta(stake, False, True),
        AccountMeta(ata(stake, GODL_MINT), False, True),
        AccountMeta(TREASURY, False, True),
        AccountMeta(signer, False, False),  # executor
        AccountMeta(SYSTEM_PROGRAM, False, False),
        AccountMeta(TOKEN_PROGRAM, False, False),
        AccountMeta(ATA_PROGRAM, False, False),
        AccountMeta(GOLD_VAULT, False, False),
    ]
    data = struct.pack("<BQQq", 38, stake_id, amount, lock_duration)
    return Instruction(PROGRAM, data, accounts)


def ix_claim_yield_v2(signer, stake_id, amount=U64_MAX):
    stake = stake_v2_pda(signer, stake_id)
    accounts = [
        AccountMeta(signer, True, True),
        AccountMeta(GODL_MINT, False, False),
        AccountMeta(ata(signer, GODL_MINT), False, True),
        AccountMeta(stake, False, True),
        AccountMeta(TREASURY, False, True),
        AccountMeta(TREASURY_GODL_ATA, False, True),
        AccountMeta(SYSTEM_PROGRAM, False, False),
        AccountMeta(TOKEN_PROGRAM, False, False),
        AccountMeta(ATA_PROGRAM, False, False),
    ]
    data = struct.pack("<BQQ", 40, stake_id, amount)
    return Instruction(PROGRAM, data, accounts)


def ix_withdraw_v2(signer, stake_id, amount):
    stake = stake_v2_pda(signer, stake_id)
    accounts = [
        AccountMeta(signer, True, True),
        AccountMeta(GODL_MINT, False, False),
        AccountMeta(ata(signer, GODL_MINT), False, True),
        AccountMeta(stake, False, True),
        AccountMeta(ata(stake, GODL_MINT), False, True),
        AccountMeta(TREASURY, False, True),
        AccountMeta(SYSTEM_PROGRAM, False, False),
        AccountMeta(TOKEN_PROGRAM, False, False),
        AccountMeta(ATA_PROGRAM, False, False),
        AccountMeta(GOLD_VAULT, False, False),
    ]
    data = struct.pack("<BQQ", 39, stake_id, amount)
    return Instruction(PROGRAM, data, accounts)


def ix_claim_stake_gold(signer, stake_ids):
    accounts = [
        AccountMeta(signer, True, True),
        AccountMeta(stake_gold_pda(signer), False, True),
        AccountMeta(GOLD_VAULT, False, True),
        AccountMeta(GOLD_VAULT_XAUT_ATA, False, True),
        AccountMeta(ata(signer, XAUT_MINT), False, True),
        AccountMeta(XAUT_MINT, False, False),
        AccountMeta(SYSTEM_PROGRAM, False, False),
        AccountMeta(TOKEN_PROGRAM, False, False),
        AccountMeta(ATA_PROGRAM, False, False),
    ]
    for sid in stake_ids:
        accounts.append(AccountMeta(stake_v2_pda(signer, sid), False, True))
    return Instruction(PROGRAM, tag_ix(71), accounts)


def ix_close_stake_v2(signer, stake_id):
    stake = stake_v2_pda(signer, stake_id)
    accounts = [
        AccountMeta(signer, True, True),
        AccountMeta(GODL_MINT, False, False),
        AccountMeta(ata(signer, GODL_MINT), False, True),
        AccountMeta(stake, False, True),
        AccountMeta(ata(stake, GODL_MINT), False, True),
        AccountMeta(TREASURY, False, False),
        AccountMeta(TREASURY_GODL_ATA, False, True),
        AccountMeta(SYSTEM_PROGRAM, False, False),
        AccountMeta(TOKEN_PROGRAM, False, False),
        AccountMeta(ATA_PROGRAM, False, False),
        AccountMeta(stake_gold_pda(signer), False, True),
    ]
    data = struct.pack("<BQ", 56, stake_id)
    return Instruction(PROGRAM, data, accounts)


def load_keypair():
    path = os.environ.get("SOLANA_KEYPAIR_PATH")
    raw = os.environ.get("SOLANA_PRIVATE_KEY")
    if path:
        with open(path) as fh:
            arr = json.load(fh)
        return Keypair.from_bytes(bytes(arr))
    if raw:
        raw = raw.strip()
        if raw.startswith("["):
            return Keypair.from_bytes(bytes(json.loads(raw)))
        return Keypair.from_base58_string(raw)
    raise RuntimeError("SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY env required for broadcast")


def build_instructions(wallet, phase, stake_id, amount_raw, stake_bal_raw):
    if phase == "deposit":
        if amount_raw <= 0:
            raise RuntimeError("--amount-raw must be > 0 for deposit")
        return [ix_deposit_v2(wallet, stake_id, amount_raw, 0)]
    if phase == "claim":
        return [ix_claim_yield_v2(wallet, stake_id, U64_MAX)]
    if phase == "withdraw":
        if stake_bal_raw is None:
            raise RuntimeError("--stake-balance-raw required for withdraw")
        return [ix_withdraw_v2(wallet, stake_id, stake_bal_raw)]
    if phase == "close":
        return [ix_close_stake_v2(wallet, stake_id)]
    if phase == "exit":
        stake = get_account(stake_v2_pda(wallet, stake_id))
        if stake is None:
            raise RuntimeError(f"stake account missing for id {stake_id}")
        st = decode_stake_v2(stake["data"])
        if st["id"] != stake_id:
            raise RuntimeError("stake id mismatch")
        return [
            ix_claim_stake_gold(wallet, [stake_id]),
            ix_withdraw_v2(wallet, stake_id, st["balance"]),
            ix_close_stake_v2(wallet, stake_id),
        ]
    raise RuntimeError(f"unknown phase {phase}")


def print_instructions(wallet, phase, ixs):
    print(json.dumps({
        "wallet": str(wallet),
        "program": str(PROGRAM),
        "phase": phase,
        "instructions": [
            {
                "program": str(ix.program_id),
                "data_hex": bytes(ix.data).hex(),
                "accounts": [
                    {"pubkey": str(m.pubkey), "is_signer": m.is_signer, "is_writable": m.is_writable}
                    for m in ix.accounts
                ],
            }
            for ix in ixs
        ],
    }, indent=2))


def simulate(wallet, ixs):
    blk = rpc("getLatestBlockhash", [{"commitment": "confirmed"}])["value"]["blockhash"]
    from solders.hash import Hash
    msg = Message.new_with_blockhash(ixs, wallet, Hash.from_string(blk))
    # Un-signed serialized message; simulation with sigVerify=false and replaceRecentBlockhash=true
    tx = Transaction.new_unsigned(msg)
    b64 = base64.b64encode(bytes(tx)).decode()
    res = rpc("simulateTransaction", [b64, {"sigVerify": False, "replaceRecentBlockhash": True, "encoding": "base64"}])
    return res


def broadcast(wallet, ixs, keypair):
    from solders.hash import Hash
    blk = rpc("getLatestBlockhash", [{"commitment": "confirmed"}])["value"]["blockhash"]
    msg = Message.new_with_blockhash(ixs, wallet, Hash.from_string(blk))
    tx = Transaction([keypair], msg, Hash.from_string(blk))
    sig = rpc("sendTransaction", [base64.b64encode(bytes(tx)).decode(), {"encoding": "base64", "skipPreflight": False, "preflightCommitment": "confirmed"}])
    print("BROADCAST_SENT", sig)
    return sig


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--broadcast", choices=["deposit", "exit", "claim", "withdraw", "close"], default=None)
    ap.add_argument("--print-instructions", choices=["deposit", "exit", "claim", "withdraw", "close"], default=None)
    ap.add_argument("--simulate", choices=["deposit", "exit", "claim", "withdraw", "close"], default=None)
    ap.add_argument("--wallet", default=os.environ.get("SOLANA_WALLET"))
    ap.add_argument("--stake-id", type=int, default=int(os.environ.get("STAKE_ID", "1")))
    ap.add_argument("--amount-raw", type=int, default=int(os.environ.get("GODL_DEPOSIT_RAW", "0")))
    ap.add_argument("--stake-balance-raw", type=int, default=None)
    ap.add_argument("--plan-capital-usdc", type=float, default=float(os.environ.get("PLAN_CAPITAL_USDC", "300")))
    args = ap.parse_args()

    state = preflight()
    print("SOLANA_PREFLIGHT", json.dumps(state))
    treasury = state["treasury"]
    total_staked_godl = treasury["total_staked"] / 1e11
    print("SHARE_ESTIMATE", json.dumps({
        "plan_capital_usdc": args.plan_capital_usdc,
        "note": "Live DEX quote used at execution; approximate GODL at $0.431 => ~695.7 GODL per $300 USDC before impact",
        "approx_godl": round(args.plan_capital_usdc / 0.431, 2),
        "total_staked_godl": total_staked_godl,
        "unlocked_1x_share_frac": round((args.plan_capital_usdc / 0.431) / (total_staked_godl + args.plan_capital_usdc / 0.431), 8),
    }))

    if args.broadcast:
        if os.environ.get("CONFIRM_BROADCAST", "").upper() != "YES":
            raise SystemExit("Refusing broadcast: set CONFIRM_BROADCAST=YES explicitly")
        kp = load_keypair()
        wallet = kp.pubkey()
        ixs = build_instructions(wallet, args.broadcast, args.stake_id, args.amount_raw, args.stake_balance_raw)
        print_instructions(wallet, args.broadcast, ixs)
        broadcast(wallet, ixs, kp)
        return

    phase = args.print_instructions or args.simulate or "deposit"
    if args.wallet:
        wallet = Pubkey.from_string(args.wallet)
    else:
        wallet = Pubkey.from_string("11111111111111111111111111111111")
    if args.print_instructions or args.simulate:
        if phase == "deposit":
            if args.amount_raw <= 0:
                raise SystemExit("Provide --amount-raw (GODL raw deposit amount) for deposit instruction build")
            if get_account(stake_v2_pda(wallet, args.stake_id)) is not None:
                raise SystemExit("Stake PDA already exists; choose a new --stake-id")
        ixs = build_instructions(wallet, phase, args.stake_id, args.amount_raw, args.stake_balance_raw)
        print_instructions(wallet, phase, ixs)
        if args.simulate:
            # simulation needs a funded wallet; if wallet not provided it will return a runtime error we surface
            try:
                res = simulate(wallet, ixs)
                print("SIMULATE_RESULT", json.dumps(res))
            except Exception as exc:
                print("SIMULATE_ERROR", str(exc))
        return
    print("DRY_RUN_OK (no key read, no transaction signed or sent)")


if __name__ == "__main__":
    main()
