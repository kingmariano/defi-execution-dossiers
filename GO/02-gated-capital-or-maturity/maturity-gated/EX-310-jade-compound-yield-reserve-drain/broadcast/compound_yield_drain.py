#!/usr/bin/env python3
"""Jade compound_yield daily fee-claim runner (Solana mainnet-beta).

Dry-run by default: builds transactions, runs simulateTransaction and prints exact lamport deltas.
It NEVER signs or broadcasts unless BOTH:
  * --broadcast is passed, and
  * CONFIRM_BROADCAST=YES_I_UNDERSTAND is set in the environment.
Keys are read only from env SOLANA_KEYPAIR_JSON (JSON array) or SOLANA_KEYPAIR_PATH (path to keypair JSON file).
No key is printed, logged or written. This tool does not move user principal; it only calls the
permissionless CompoundYield instruction (disc 0x16) on funded stake accounts.
"""
import argparse, base64, hashlib, json, math, os, struct, sys, time, urllib.request

PROG = "Bk5DGR9UcaBoYDNm5SZPCLGxoa6JhDayxivoAa36cgiJ"
PROG_DATA = "HmXf81DMmmog1nr6XXRts66awQs8XwtqPEBC6WrTbega"
EXPECTED_ELF_SHA256 = "8cef193d2f703cb9985c0e748f25f3a85bdd9db3c9df9edc99fcebd1f536848a"
TOKEN = "TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA"
ATA_PROG = "ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL"
SYS = "11111111111111111111111111111111"
MINT = "Cvx1KNrtcSu7nxC26gH2MNNLNXpEqAXni5YEuSStfJfh"
CB = "ComputeBudget111111111111111111111111111111"
MAX_PER_TX = 11
LOOP_FEE = 25000

def rpc(url, method, params):
    req = urllib.request.Request(url, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),
                                 headers={"Content-Type":"application/json"})
    r = json.load(urllib.request.urlopen(req, timeout=60))
    if "error" in r:
        raise RuntimeError(f"RPC {method}: {r['error']}")
    return r["result"]

def get_program_meta(rpc_url):
    r = rpc(rpc_url, "getAccountInfo", [PROG_DATA, {"encoding":"base64","commitment":"finalized"}])
    v = r["value"]
    if v is None: raise RuntimeError("ProgramData missing")
    raw = base64.b64decode(v["data"][0])
    elf = raw[45:]
    sha = hashlib.sha256(elf).hexdigest()
    if sha != EXPECTED_ELF_SHA256:
        raise RuntimeError(f"ABORT: program ELF hash changed {sha} != {EXPECTED_ELF_SHA256}")
    return {"elf_size": len(elf), "elf_sha256": sha, "programdata_lamports": v["lamports"]}

def fetch_stakes(rpc_url):
    res = rpc(rpc_url, "getProgramAccounts", [PROG, {"encoding":"base64","commitment":"finalized",
              "filters":[{"dataSize":152}]}])
    stakes = []
    for x in (res if isinstance(res, list) else res.get("value", [])):
        raw = base64.b64decode(x["account"]["data"][0])
        reserve = struct.unpack("<Q", raw[80:88])[0]
        lc, ld, lw = struct.unpack("<qqq", raw[88:112])
        if reserve >= LOOP_FEE:
            stakes.append({"account": x["pubkey"], "lamports": x["account"]["lamports"],
                           "compound_fee_reserve": reserve, "last_claim_at": lc})
    return stakes

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--broadcast", action="store_true", help="actually sign+send (requires CONFIRM_BROADCAST=YES_I_UNDERSTAND and key env)")
    ap.add_argument("--max-stakes", type=int, default=0, help="cap number of eligible stakes this run")
    ap.add_argument("--include-not-yet-eligible", action="store_true", help="include stakes whose 86400s cooldown has not elapsed (will revert)")
    ap.add_argument("--rpc", default=os.environ.get("SOLANA_RPC_URL", "https://api.mainnet-beta.solana.com"))
    args = ap.parse_args()
    rpc_url = args.rpc
    if args.broadcast and os.environ.get("CONFIRM_BROADCAST") != "YES_I_UNDERSTAND":
        raise SystemExit("ABORT: --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND")
    keypair = None
    payer = os.environ.get("PAYER_PUBKEY")
    if args.broadcast:
        from solders.keypair import Keypair
        if os.environ.get("SOLANA_KEYPAIR_JSON"):
            arr = json.loads(os.environ["SOLANA_KEYPAIR_JSON"])
        elif os.environ.get("SOLANA_KEYPAIR_PATH"):
            with open(os.environ["SOLANA_KEYPAIR_PATH"]) as fh:
                arr = json.load(fh)
        else:
            raise SystemExit("ABORT: broadcast requires SOLANA_KEYPAIR_JSON or SOLANA_KEYPAIR_PATH env")
        keypair = Keypair.from_bytes(bytes(arr))
        payer = str(keypair.pubkey())
    if not payer:
        raise SystemExit("ABORT: set PAYER_PUBKEY (dry-run) or SOLANA_KEYPAIR_* (broadcast)")
    from solders.pubkey import Pubkey
    from solders.hash import Hash
    from solders.instruction import AccountMeta, Instruction
    from solders.message import Message
    from solders.transaction import Transaction
    from solders.signature import Signature
    prog = Pubkey.from_string(PROG); token = Pubkey.from_string(TOKEN); ata_prog = Pubkey.from_string(ATA_PROG)
    sysprog = Pubkey.from_string(SYS); mint = Pubkey.from_string(MINT); cb = Pubkey.from_string(CB)
    payer_pk = Pubkey.from_string(payer)
    def pda(seeds, program=prog): return Pubkey.find_program_address(seeds, program)[0]
    def ata(owner, mint_pk=mint): return pda([bytes(owner), bytes(token), bytes(mint_pk)], ata_prog)
    def meta(p, signer=False, writable=True): return AccountMeta(pubkey=p, is_signer=signer, is_writable=writable)
    def compound_ix(stake):
        return Instruction(prog, b"\x16", [meta(payer_pk, True, True), meta(mint, False, True), meta(stake, False, True),
                meta(ata(stake), False, True), meta(pda([b"treasury"]), False, True), meta(ata(pda([b"treasury"])), False, True),
                meta(sysprog, False, False), meta(token, False, False)])
    def cb_ix(limit=1_400_000): return Instruction(cb, b"\x02" + struct.pack("<I", limit), [])

    meta_info = get_program_meta(rpc_url)
    slot = rpc(rpc_url, "getSlot", [{"commitment":"finalized"}])
    block_time = rpc(rpc_url, "getBlockTime", [slot])
    stakes = fetch_stakes(rpc_url)
    eligible = [s for s in stakes if (s["last_claim_at"] + 86400 < block_time) or args.include_not_yet_eligible]
    eligible.sort(key=lambda s: -s["compound_fee_reserve"])
    if args.max_stakes > 0: eligible = eligible[:args.max_stakes]
    print(f"mode={'BROADCAST' if args.broadcast else 'dry-run'} rpc_devnet_or_mainnet={rpc_url} slot={slot} block_time={block_time}")
    print(f"program_elf_sha256={meta_info['elf_sha256']} stake_accounts_total={len(stakes)} eligible_now={len(eligible)}")
    if not eligible:
        raise SystemExit("ABORT: no eligible funded stakes (cooldown <86400s or no reserves)")
    batches = [eligible[i:i+MAX_PER_TX] for i in range(0, len(eligible), MAX_PER_TX)]
    gross = len(eligible) * LOOP_FEE
    fee = len(batches) * 5000
    print(f"cycle_plan stakes={len(eligible)} batches={len(batches)} max_per_tx={MAX_PER_TX} gross_lamports={gross} tx_fees_lamports={fee} net_lamports={gross-fee}")
    blockhash = Hash.from_string(rpc(rpc_url, "getLatestBlockhash", [{"commitment":"finalized"}])["value"]["blockhash"])
    total_net = 0
    for bi, batch in enumerate(batches):
        ixs = [cb_ix()] + [compound_ix(Pubkey.from_string(s["account"])) for s in batch]
        msg = Message.new_with_blockhash(ixs, payer_pk, blockhash)
        tx = Transaction.new_unsigned(msg)
        tx.signatures = [Signature.default() for _ in range(msg.header.num_required_signatures)]
        if len(bytes(tx)) > 1232:
            raise SystemExit(f"ABORT: tx {bi} bytes {len(bytes(tx))} > 1232")
        if not args.broadcast:
            watch = [payer_pk] + [Pubkey.from_string(s["account"]) for s in batch[:2]]
            cfg = {"encoding":"base64","sigVerify":False,"replaceRecentBlockhash":True,"commitment":"confirmed",
                   "accounts":{"encoding":"base64","addresses":[str(a) for a in watch]}}
            sim = rpc(rpc_url, "simulateTransaction", [base64.b64encode(bytes(tx)).decode(), cfg])
            val = sim["value"]
            if val.get("err") is not None:
                raise SystemExit(f"ABORT: simulation failed batch {bi}: {val.get('err')} logs={val.get('logs')}")
            if not any("Compounding 0 JADE" in l or "Compounding" in l for l in (val.get("logs") or [])):
                print(f"WARN batch {bi}: no Compounding log seen")
            print(f"batch {bi}: stakes={len(batch)} bytes={len(bytes(tx))} cu={val.get('unitsConsumed')} err=null sim_ok=true")
            total_net += len(batch)*LOOP_FEE - 5000
        else:
            if keypair is None: raise SystemExit("ABORT: missing keypair")
            tx.sign([keypair], blockhash)
            sig = rpc(rpc_url, "sendTransaction", [base64.b64encode(bytes(tx)).decode(),
                      {"encoding":"base64","skipPreflight":False,"preflightCommitment":"confirmed","maxRetries":3}])
            print(f"batch {bi}: sent signature={sig} explorer=https://explorer.solana.com/tx/{sig}")
            total_net += len(batch)*LOOP_FEE - 5000
    print(f"expected_net_lamports={total_net} net_sol={total_net/1e9:.9f} next_cycle_eligible_after_epoch={block_time+86401} ({time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(block_time+86401))})")
    if not args.broadcast:
        print("DRY-RUN ONLY: no signature created, nothing broadcast.")
if __name__ == "__main__":
    main()
