#!/usr/bin/env python3
"""Fresh read-only Solana mainnet verification for EX-334 Helio fee bypass.
No transaction is signed or broadcast. Uses simulateTransaction(sigVerify=false)."""
import base64, hashlib, json, struct, time, zlib, urllib.request
from pathlib import Path
from solders.pubkey import Pubkey
from solders.instruction import Instruction, AccountMeta
from solders.message import Message
from solders.transaction import VersionedTransaction
from solders.signature import Signature
from solders.hash import Hash

OUT = Path(__file__).with_name("live_solana.json")
RPCS = ["https://solana-rpc.publicnode.com", "https://api.mainnet-beta.solana.com"]
RPC = RPCS[0]
TOKEN = "TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA"
ATA_PROG = "ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL"
SYSTEM = "11111111111111111111111111111111"
P1 = "ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4"
P2 = "3KPRuKWxV6PtneZXbokMBwdF4T9brCFx7FcmKJ2tPqqt"
P1_PD = "Hzfe2FnvTqSDbGDaVco4xETgSsjxD5EeUCn3e7hss8Tk"
P2_PD = "CKnnaxYJkzKYErdicN4vVgVSfDwrkEHkZUsRWXHK8P5v"
HELIO_FEE = "FudPMePeNqmnjMX19zEKDfGXpbp6HAdW6ZGprB5gYRTZ"
DAO_FEE = "JBGUGPmKUEHCpxGGoMowQxoV4c7HyqxEnyrznVPxftqk"
IDL_ACCT = "5hVtMoA23K3Fw94Mu9sxb8WE2vR1edEPcK9CSWLnDHNx"
P1_ACCT = "EwHKf84aPb7xQzgLPq4ZXyZG8JjmBgup6yJ1MzQ5ocB3"
ATTACKER = "9xQeWvG816bUx9EPjHmaT23yvVM2ZWbrrpZb9PusVFin"  # a public system address not the recipient

def rpc(method, params):
    global RPC
    last = None
    for attempt in range(6):
        url = RPCS[attempt % len(RPCS)]
        try:
            req = urllib.request.Request(url, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),
                headers={"content-type":"application/json","user-agent":"exec-campaign-readonly/1.0"})
            with urllib.request.urlopen(req, timeout=45) as r:
                d = json.load(r)
            if "error" in d:
                last = d
            else:
                return d
        except Exception as e:
            last = repr(e)
        time.sleep(2)
    return {"error": {"message": repr(last)}}

def b64(acct):
    return base64.b64decode(acct["data"][0])

def disc(name):
    return hashlib.sha256(f"global:{name}".encode()).digest()[:8]

TOKEN_PK = Pubkey.from_string(TOKEN)
ATA_PK = Pubkey.from_string(ATA_PROG)
SYS_PK = Pubkey.from_string(SYSTEM)
P1_PK = Pubkey.from_string(P1)

def ata(owner, mint):
    return Pubkey.find_program_address([bytes(owner), bytes(TOKEN_PK), bytes(mint)], ATA_PK)[0]

# Fresh slot
slot0 = rpc("getSlot", [{"commitment":"finalized"}]).get("result")
epoch = rpc("getEpochInfo", [{"commitment":"finalized"}]).get("result")
bh = rpc("getLatestBlockhash", [{"commitment":"finalized"}]).get("result")
res = {
 "rpc_primary": RPC,
 "fresh_slot": slot0,
 "fresh_block_time": rpc("getBlockTime", [slot0]).get("result"),
 "epoch_info": epoch,
 "latest_blockhash": bh,
 "programs": {},
 "payment_account": {},
 "simulations": {},
}

# P1/P2 program + programdata accounts and ELF sha256
for label, prog, pd in [("P1",P1,P1_PD),("P2",P2,P2_PD)]:
    pa = rpc("getAccountInfo", [prog, {"encoding":"base64","commitment":"finalized"}]).get("result",{}).get("value")
    pda = rpc("getAccountInfo", [pd, {"encoding":"base64","commitment":"finalized"}]).get("result",{}).get("value")
    obj = {"program": prog, "program_account_slot": rpc("getSlot",[{"commitment":"finalized"}]).get("result")}
    if pa:
        raw_pa = b64(pa)
        obj["program_owner"] = pa.get("owner")
        obj["program_executable"] = pa.get("executable")
        obj["program_data_len"] = len(raw_pa)
        # executable program account: 4-byte state + 32-byte programdata pubkey
        if len(raw_pa) >= 36:
            pdkey = Pubkey.from_bytes(raw_pa[4:36])
            obj["programdata_from_program_account"] = str(pdkey)
            obj["programdata_matches_dossier"] = (str(pdkey) == pd)
    if pda:
        raw_pd = b64(pda)
        obj["programdata_owner"] = pda.get("owner")
        obj["programdata_len"] = len(raw_pd)
        # UpgradeableLoaderState::ProgramData layout: u32 variant, u64 slot, Option<Pubkey> option u8 + pubkey, ELF
        if len(raw_pd) > 45:
            obj["last_deploy_slot"] = struct.unpack("<Q", raw_pd[4:12])[0]
            opt = raw_pd[12]
            obj["upgrade_authority_option"] = opt
            if opt == 1 and len(raw_pd) >= 45:
                obj["upgrade_authority"] = str(Pubkey.from_bytes(raw_pd[13:45]))
                elf = raw_pd[45:]
            else:
                elf = raw_pd[13:]
            obj["elf_len"] = len(elf)
            obj["elf_sha256"] = hashlib.sha256(elf).hexdigest()
    res["programs"][label] = obj

# IDL account decode
idl_info = rpc("getAccountInfo", [IDL_ACCT, {"encoding":"base64","commitment":"finalized"}]).get("result",{}).get("value")
if idl_info:
    raw = b64(idl_info)
    idl_obj = {"account": IDL_ACCT, "owner": idl_info.get("owner"), "len": len(raw), "discriminator": raw[:8].hex()}
    try:
        # Anchor IDL account: 8 discriminator, 32 authority, 4 length, zlib data
        auth = Pubkey.from_bytes(raw[8:40])
        ln = struct.unpack("<I", raw[40:44])[0]
        data = raw[44:44+ln]
        idl_obj["authority"] = str(auth)
        idl_obj["compressed_len"] = ln
        idl_json = json.loads(zlib.decompress(data).decode())
        idl_obj["metadata"] = idl_json.get("metadata")
        idl_obj["instructions"] = {ix["name"]: ix.get("args", []) for ix in idl_json.get("instructions", [])}
        idl_obj["accounts"] = [a.get("name") for a in idl_json.get("accounts", [])]
    except Exception as e:
        idl_obj["decode_error"] = repr(e)
        idl_obj["raw_prefix_b64_hex"] = raw[:80].hex()
    res["idl"] = idl_obj

# Payment account state
acct = rpc("getAccountInfo", [P1_ACCT, {"encoding":"base64","commitment":"finalized"}]).get("result",{}).get("value")
if acct:
    raw = b64(acct)
    amount, withdrawal, start_at, end_at, interval = struct.unpack("<5Q", raw[8:48])
    sender = Pubkey.from_bytes(raw[48:80]); sender_tokens = Pubkey.from_bytes(raw[80:112])
    recipient = Pubkey.from_bytes(raw[112:144]); recipient_tokens = Pubkey.from_bytes(raw[144:176])
    mint = Pubkey.from_bytes(raw[176:208])
    pay = Pubkey.from_string(P1_ACCT)
    pay_tokens = ata(pay, mint)
    pda_signer = Pubkey.find_program_address([bytes(pay)], P1_PK)[0]
    helio_fee_ata = ata(Pubkey.from_string(HELIO_FEE), mint)
    dao_fee_ata = ata(Pubkey.from_string(DAO_FEE), mint)
    tok = rpc("getAccountInfo", [str(pay_tokens), {"encoding":"base64","commitment":"finalized"}]).get("result",{}).get("value")
    token_bal = int.from_bytes(b64(tok)[64:72], "little") if tok else None
    recinfo = rpc("getAccountInfo", [str(recipient), {"encoding":"base64","commitment":"finalized"}]).get("result",{}).get("value")
    res["payment_account"] = {
      "address": P1_ACCT, "owner": acct.get("owner"), "data_len": len(raw),
      "amount_raw": amount, "withdrawal_raw": withdrawal, "start_at": start_at, "end_at": end_at,
      "interval": interval, "sender": str(sender), "sender_token_account": str(sender_tokens),
      "recipient": str(recipient), "recipient_token_account": str(recipient_tokens),
      "mint": str(mint), "payment_token_account": str(pay_tokens),
      "payment_token_balance_raw": token_bal, "pda_signer": str(pda_signer),
      "helio_fee_token_account": str(helio_fee_ata), "dao_fee_token_account": str(dao_fee_ata),
      "recipient_account_info": {"exists": recinfo is not None, "owner": recinfo.get("owner") if recinfo else None,
        "lamports": recinfo.get("lamports") if recinfo else None,
        "data_len": len(b64(recinfo)) if recinfo else None},
      "live_at_slot": rpc("getSlot",[{"commitment":"finalized"}]).get("result"),
      "expired": (end_at < (res.get("fresh_block_time") or 0)),
    }

    def p1_withdraw(signer, base_fee):
        keys = [
            AccountMeta(signer, True, True), AccountMeta(recipient, False, True),
            AccountMeta(recipient_tokens, False, True), AccountMeta(pay, False, True),
            AccountMeta(pay_tokens, False, True), AccountMeta(helio_fee_ata, False, True),
            AccountMeta(dao_fee_ata, False, True), AccountMeta(Pubkey.from_string(HELIO_FEE), False, False),
            AccountMeta(Pubkey.from_string(DAO_FEE), False, False), AccountMeta(pda_signer, False, False),
            AccountMeta(mint, False, False), AccountMeta(TOKEN_PK, False, False), AccountMeta(SYS_PK, False, False),
        ]
        return Instruction(P1_PK, disc("withdraw") + struct.pack("<Q", base_fee), keys)

    def sim(ix, payer, label, fee_payer=None):
        if fee_payer is None: fee_payer = payer
        bh2 = rpc("getLatestBlockhash", [{"commitment":"confirmed"}]).get("result",{}).get("value",{}).get("blockhash")
        msg = Message.new_with_blockhash([ix], fee_payer, Hash.from_string(bh2))
        tx = VersionedTransaction.populate(msg, [Signature.default()] * msg.header.num_required_signatures)
        d = rpc("simulateTransaction", [base64.b64encode(bytes(tx)).decode(), {
            "encoding":"base64","sigVerify":False,"replaceRecentBlockhash":True,"commitment":"confirmed"}])
        v = (d.get("result") or {}).get("value") or {}
        logs = v.get("logs") or []
        return {"label": label, "slot": (rpc("getSlot",[{"commitment":"confirmed"}]).get("result")),
                "error": v.get("err"), "unitsConsumed": v.get("unitsConsumed"), "logs": logs,
                "amount_logs": [l for l in logs if "Amount" in l or "fee" in l.lower() or "Error" in l]}

    recipient_pk = Pubkey.from_string(str(recipient))
    attacker_pk = Pubkey.from_string(ATTACKER)
    res["simulations"]["p1_withdraw_baseFee_0_recipient_signer"] = sim(p1_withdraw(recipient_pk, 0), recipient_pk, "withdraw(baseFee=0), recipient signer")
    res["simulations"]["p1_withdraw_baseFee_35_recipient_signer"] = sim(p1_withdraw(recipient_pk, 35), recipient_pk, "withdraw(baseFee=35), recipient signer")
    res["simulations"]["p1_withdraw_baseFee_0_attacker_signer_negative_control"] = sim(p1_withdraw(attacker_pk, 0), attacker_pk, "withdraw(baseFee=0), non-recipient attacker signer (negative control; funded fee payer recipient)", fee_payer=recipient_pk)
    res["simulations"]["p1_withdraw_baseFee_10000_recipient_signer_upper_bound_control"] = sim(p1_withdraw(recipient_pk, 10000), recipient_pk, "withdraw(baseFee=10000), recipient signer (upper-bound control)")

OUT.write_text(json.dumps(res, indent=2))
print("wrote", OUT)
print("slot", res["fresh_slot"], "epoch", epoch)
for k,v in res["programs"].items(): print(k, v.get("elf_sha256"), v.get("last_deploy_slot"), v.get("upgrade_authority"))
print("payment token balance", res["payment_account"].get("payment_token_balance_raw"), "recipient", res["payment_account"].get("recipient"))
for k,v in res["simulations"].items(): print(k, "err=",v.get("error"), "amount_logs=",v.get("amount_logs"))
if "idl" in res: print("IDL instructions", list((res["idl"].get("instructions") or {}).keys())[:30], "decode_error", res["idl"].get("decode_error"))
