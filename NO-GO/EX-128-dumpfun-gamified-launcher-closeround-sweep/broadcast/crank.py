#!/usr/bin/env python3
"""Guarded Solana execution helper for EX-128 (Dumpfun Gamified Launcher).

Safety rules:
- Default mode is --dry-run (read-only preflight; no signing/sending unless a
  private key is supplied only for local simulateTransaction).
- --broadcast requires CONFIRM_BROADCAST=YES and SOLANA_PRIVATE_KEY from env.
- Keys are never printed or written to disk.
- Live state at slot 485,521,110 (and recheck slot 485,536,033) has the VRF
  request still Pending and the VrfResult unfulfilled. This script aborts at
  that gate; it only becomes actionable if the project VRF oracle fulfills.
"""
import argparse
import base64
import json
import os
import struct
import sys
import time
import urllib.request

PROGRAM = "Minefw2Nic7LBvSw9rN59e8wycUzrKMBF2PZzFHKsqd"
LC = "7P8vw2EyLpdL7d4sCUHfLBfeH9yScQgpaBhTRSVUpE9e"
BOARD = "Cpd16YtfYxj3HuzSRTztqtikhmwsj3KVtQVFJUZewKy2"
ROUND = "HHuprFaakDxkzAaEFxfGoyTiPX3oDmYvWDvg2Ss3usPN"
NEXT_ROUND = "GMHxs8LNaEMr9kagpaWaHKWFc5BKpTERAc7fKp7eXgCU"
VRF_RESULT = "g5WKqYCwu9i8h4ZMAesSo8SV3XT2MKpCfwFfScG3rAY"
VRF_REQUEST = "6JPpGDQJAVXBirMrKZmy4AYzsuHjTYJF8ABJCSGrExkr"
CREATOR = "FRs6bEk77UGVWrPy1NnryZyCmMeXZ3yEKKWhwj9F3KyC"
TREASURY = "jAvSW1LeQGauZ3rRkR8ysaH4ag3yAheX7vGGTb926vy"
GLOBAL_MOTHERLODE = "Ht3J3Q4RsirUqCoWLNBYU8kWk2KEm462Do9QKTQmEuqx"
SYSTEM_PROGRAM = "11111111111111111111111111111111"
ROUND_ID = 15

RESET_DISC = bytes([23, 81, 251, 84, 138, 183, 240, 214])
CLOSE_DISC = bytes([149, 14, 81, 88, 230, 226, 234, 37])
PICK_DISC = bytes([227, 62, 25, 73, 132, 106, 68, 96])


def rpc_call(url, method, params):
    req = urllib.request.Request(
        url,
        data=json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=45) as r:
        body = json.load(r)
    if "error" in body:
        raise RuntimeError(f"RPC {method} error: {body['error']}")
    return body["result"]


def get_account(url, pubkey):
    res = rpc_call(url, "getAccountInfo", [pubkey, {"encoding": "base64", "commitment": "finalized"}])
    v = res.get("value")
    if v is None:
        return None
    return {
        "lamports": v["lamports"],
        "owner": v["owner"],
        "data": base64.b64decode(v["data"][0]),
    }


def get_balance(url, pubkey):
    a = get_account(url, pubkey)
    return a["lamports"] if a else 0


def load_keypair():
    secret = os.environ.get("SOLANA_PRIVATE_KEY", "").strip()
    if not secret:
        return None
    try:
        from solders.keypair import Keypair
    except Exception as e:
        raise RuntimeError("solders is required for signing/simulation: pip install solders") from e
    if secret.startswith("["):
        arr = json.loads(secret)
        return Keypair.from_bytes(bytes(arr))
    return Keypair.from_base58_string(secret)


def read_state(url):
    slot = rpc_call(url, "getSlot", [{"commitment": "finalized"}])
    vrf = get_account(url, VRF_RESULT)
    request = get_account(url, VRF_REQUEST)
    state = {
        "slot": slot,
        "vrf_exists": vrf is not None,
        "vrf_lamports": vrf["lamports"] if vrf else 0,
        "fulfilled": vrf["data"][80] if vrf and len(vrf["data"]) > 80 else None,
        "winner_picked": vrf["data"][82] if vrf and len(vrf["data"]) > 82 else None,
        "winning_square": vrf["data"][83] if vrf and len(vrf["data"]) > 83 else None,
        "winner_picked_at": struct.unpack_from("<q", vrf["data"], 84)[0] if vrf and len(vrf["data"]) >= 92 else 0,
        "request_exists": request is not None,
        "request_status": request["data"][136] if request and len(request["data"]) > 136 else None,
        "round_lamports": get_balance(url, ROUND),
        "board_lamports": get_balance(url, BOARD),
        "next_round_exists": get_account(url, NEXT_ROUND) is not None,
    }
    board = get_account(url, BOARD)
    state["board_round_id"] = struct.unpack_from("<Q", board["data"], 40)[0] if board and len(board["data"]) >= 48 else None
    return state


def log(msg):
    print(msg, flush=True)


def preflight_report(state):
    log(f"slot={state['slot']} vrf_result_fulfilled={state['fulfilled']} winner_picked={state['winner_picked']} winning_square={state['winning_square']}")
    log(f"pending_request_exists={state['request_exists']} status={state['request_status']} (0=Pending)")
    log(f"board_round_id={state['board_round_id']} round15_lamports={state['round_lamports']} board_lamports={state['board_lamports']} next_round_exists={state['next_round_exists']}")


def build_instructions_and_send(url, state, keypair, broadcast):
    from solders.pubkey import Pubkey
    from solders.instruction import Instruction, AccountMeta
    from solders.message import Message
    from solders.transaction import Transaction

    payer = keypair.pubkey()
    system = Pubkey.from_string(SYSTEM_PROGRAM)

    def meta(pk, signer=False, writable=False):
        return AccountMeta(Pubkey.from_string(pk), signer, writable)

    def send_tx(ixs, label, simulate_only):
        blockhash = rpc_call(url, "getLatestBlockhash", [{"commitment": "confirmed"}])["value"]["blockhash"]
        from solders.hash import Hash
        bh = Hash.from_string(blockhash)
        msg = Message.new_with_blockhash(ixs, payer, bh)
        tx = Transaction.new_unsigned(msg)
        tx.sign([keypair], bh)
        raw = base64.b64encode(bytes(tx)).decode()
        if simulate_only:
            sim = rpc_call(url, "simulateTransaction", [raw, {"encoding": "base64", "sigVerify": False, "replaceRecentBlockhash": True, "commitment": "confirmed"}])
            log(f"{label} simulation err={sim.get('value', {}).get('err')} units={sim.get('value', {}).get('unitsConsumed')} logs={sim.get('value', {}).get('logs', [])[:4]}")
            if sim.get("value", {}).get("err") is not None:
                raise RuntimeError(f"{label} simulation failed")
            return None
        if os.environ.get("CONFIRM_BROADCAST", "NO") != "YES":
            raise RuntimeError("broadcast blocked: set CONFIRM_BROADCAST=YES")
        sig = rpc_call(url, "sendTransaction", [raw, {"encoding": "base64", "skipPreflight": False, "preflightCommitment": "confirmed", "maxRetries": 3}])
        log(f"{label} sent signature={sig}")
        # Bounded confirmation poll; never blocks indefinitely.
        for _ in range(20):
            st = rpc_call(url, "getSignatureStatuses", [[sig], {"searchTransactionHistory": False}])["value"][0]
            if st and (st.get("confirmationStatus") in ("confirmed", "finalized") or st.get("err")):
                log(f"{label} status={st.get('confirmationStatus')} err={st.get('err')}")
                return sig
            time.sleep(1.5)
        log(f"{label} submitted; confirmation not observed within poll window")
        return sig

    if state["fulfilled"] != 1:
        raise RuntimeError("NO-GO gate: VrfResult is not fulfilled; oracle authority fulfillment required")
    if state["next_round_exists"] or state["board_round_id"] != ROUND_ID:
        raise RuntimeError("state changed: round 15 is no longer the current unreset round")

    if state["winner_picked"] == 0:
        ixs = [
            Instruction(
                Pubkey.from_string(PROGRAM),
                PICK_DISC,
                [
                    meta(str(payer), True, False),
                    meta(LC, False, False),
                    meta(BOARD, False, False),
                    meta(ROUND, False, True),
                    meta(VRF_RESULT, False, True),
                ],
            )
        ]
        return send_tx(ixs, "pick_winner", not broadcast)

    # winner already picked: enforce 3600s cooldown from live chain time
    now = int(time.time())
    if state["winner_picked_at"] > 0 and now < state["winner_picked_at"] + 3600:
        raise RuntimeError(f"cooldown not elapsed: wait {state['winner_picked_at'] + 3600 - now}s")

    reset_ix = Instruction(
        Pubkey.from_string(PROGRAM),
        RESET_DISC,
        [
            meta(str(payer), True, True),
            meta(LC, False, False),
            meta(BOARD, False, True),
            meta(ROUND, False, True),
            meta(NEXT_ROUND, False, True),
            meta(VRF_RESULT, False, True),
            meta(CREATOR, False, True),
            meta(TREASURY, False, True),
            meta(GLOBAL_MOTHERLODE, False, True),
            AccountMeta(system, False, False),
        ],
    )
    close_ix = Instruction(
        Pubkey.from_string(PROGRAM),
        CLOSE_DISC + struct.pack("<Q", ROUND_ID),
        [
            meta(str(payer), True, True),
            meta(LC, False, False),
            meta(BOARD, False, False),
            meta(ROUND, False, True),
        ],
    )
    # Historical mainnet tx 66k2NA... proves reset + close_round in one tx.
    return send_tx([reset_ix, close_ix], "reset_close_round15", not broadcast)


def main():
    ap = argparse.ArgumentParser(description="EX-128 guarded crank (dry-run default)")
    ap.add_argument("--dry-run", action="store_true", help="preflight only (default)")
    ap.add_argument("--broadcast", action="store_true", help="send tx; requires CONFIRM_BROADCAST=YES and SOLANA_PRIVATE_KEY")
    ap.add_argument("--simulate", action="store_true", help="with key available, build+simulate when gate open (no send)")
    args = ap.parse_args()
    url = os.environ.get("SOLANA_RPC_URL", "https://api.mainnet-beta.solana.com")
    if args.broadcast and args.dry_run:
        log("ABORT: choose either --dry-run or --broadcast")
        return 2
    mode = "broadcast" if args.broadcast else "dry-run"
    log(f"mode={mode} rpc={url.split('?')[0]}")
    state = read_state(url)
    preflight_report(state)

    if args.broadcast and os.environ.get("CONFIRM_BROADCAST", "NO") != "YES":
        log("ABORT: --broadcast requires CONFIRM_BROADCAST=YES")
        return 2

    # Hard live gate: do not build/sign/send while VRF unfulfilled.
    if state["fulfilled"] != 1:
        log("NO-GO: VrfResult is unfulfilled (pending VRF request status 0); project oracle authority key required.")
        log("Abort condition hit; no transaction signed or sent. Exit 0 for dry-run, 2 for broadcast.")
        return 0 if not args.broadcast else 2

    keypair = load_keypair()
    if keypair is None:
        log("ABORT: SOLANA_PRIVATE_KEY not set" if args.broadcast else "DRY-RUN: gate open; set SOLANA_PRIVATE_KEY to simulate locally, or use --broadcast with confirmation")
        return 2 if args.broadcast else 0
    try:
        build_instructions_and_send(url, state, keypair, broadcast=args.broadcast)
    except Exception as e:
        log(f"ABORT: {e}")
        return 2
    if args.broadcast:
        log("Broadcast step complete. If step was pick_winner, wait >=3600s cooldown then rerun.")
    else:
        log("DRY-RUN simulation complete; no transaction sent.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
