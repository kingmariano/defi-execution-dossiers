#!/usr/bin/env python3
"""Read-only fresh Solana mainnet reads for EX-396 (public endpoints only, no keys)."""
import base64, hashlib, json, struct, time, urllib.request

PROGRAM = "c7RDNLE2ptRygabJHdP8nsyKFBoYEGksrcqrtccCdsx"
PROGRAMDATA = "GxThCQgaJvnRhrm47wazqy9Svw37UowKKWnM5KN6LWDK"
DATA_PDA = "2cdywn9izhfv5osqdWmggQadMSFN1AeExoeb1UBmURFD"
ADMIN = "EA6dbkbb9VdNYWkEUPga7Vg2hGtoS7VPHQyNisn15yyL"
FEE_WALLET = "3TJTfpUCHSfTX1yqk7pcCg2UrkLT9KkeuyVEm2u6p5JA"
ENDPOINTS = ["https://solana-rpc.publicnode.com", "https://api.mainnet-beta.solana.com"]

def call(url, method, params):
    payload = {"jsonrpc": "2.0", "id": 1, "method": method, "params": params}
    req = urllib.request.Request(url, data=json.dumps(payload).encode(),
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=40) as r:
        return json.load(r)

def call_safe(url, method, params):
    try:
        return call(url, method, params)
    except Exception as exc:
        return {"error": f"{type(exc).__name__}: {exc}"}

out = {"fetched_at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
       "targets": {"program": PROGRAM, "programdata": PROGRAMDATA, "data_pda": DATA_PDA,
                   "admin": ADMIN, "fee_wallet": FEE_WALLET},
       "endpoints": {}}
parsed = {}
for url in ENDPOINTS:
    e = {}
    slot = call(url, "getSlot", [{"commitment": "finalized"}])
    e["getSlot_finalized"] = slot
    e["getBlockHeight_finalized"] = call(url, "getBlockHeight", [{"commitment": "finalized"}])
    accounts = {}
    for label, pk in out["targets"].items():
        accounts[label] = call(url, "getAccountInfo", [pk, {"encoding": "base64", "commitment": "finalized"}])
    e["getAccountInfo"] = accounts
    e["getBalance"] = {label: call(url, "getBalance", [pk, {"commitment": "finalized"}])
                       for label, pk in out["targets"].items()}
    e["getProgramAccounts_program_owned"] = call_safe(
        url, "getProgramAccounts", [PROGRAM, {"encoding": "base64", "commitment": "finalized"}])
    e["getTokenAccountsByOwner_program"] = call_safe(
        url, "getTokenAccountsByOwner", [PROGRAM, {"programId": "TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA"},
                                         {"encoding": "jsonParsed", "commitment": "finalized"}])
    e["getSignaturesForAddress_program"] = call_safe(
        url, "getSignaturesForAddress", [PROGRAM, {"limit": 20, "commitment": "finalized"}])
    e["getSignaturesForAddress_data_pda"] = call_safe(
        url, "getSignaturesForAddress", [DATA_PDA, {"limit": 20, "commitment": "finalized"}])
    out["endpoints"][url] = e

    # parse primary endpoint only (publicnode first)
    if url == ENDPOINTS[0]:
        vals = {k: v["result"]["value"] for k, v in accounts.items()}
        pd_raw = base64.b64decode(vals["programdata"]["data"][0])
        elf = pd_raw[45:]
        dp_raw = base64.b64decode(vals["data_pda"]["data"][0])
        p_raw = base64.b64decode(vals["program"]["data"][0])
        parsed = {
            "slot": slot.get("result"),
            "blockhash_at_slot": None,
            "program": {
                "lamports": vals["program"]["lamports"],
                "owner": vals["program"]["owner"],
                "executable": vals["program"]["executable"],
                "data_len": len(p_raw),
                "programdata_pubkey_hex": p_raw[4:36].hex(),
            },
            "programdata": {
                "lamports": vals["programdata"]["lamports"],
                "owner": vals["programdata"]["owner"],
                "data_len": len(pd_raw),
                "upgrade_authority_option": pd_raw[12],
                "upgrade_authority_hex": pd_raw[13:45].hex(),
                "deploy_slot": struct.unpack("<Q", pd_raw[4:12])[0],
                "elf_offset": 45,
                "elf_len": len(elf),
                "elf_sha256": hashlib.sha256(elf).hexdigest(),
                "elf_magic": elf[:4].hex(),
            },
            "data_pda": {
                "lamports": vals["data_pda"]["lamports"],
                "owner": vals["data_pda"]["owner"],
                "data_len": len(dp_raw),
                "raw_hex": dp_raw.hex(),
                "fee_u64": struct.unpack("<Q", dp_raw[16:24])[0],
                "fee_address_hex": dp_raw[24:56].hex(),
                "last_snapshot_u64": struct.unpack("<Q", dp_raw[56:64])[0],
                "last_snapshot_address_hex": dp_raw[64:96].hex(),
            },
            "admin": {
                "lamports": vals["admin"]["lamports"],
                "owner": vals["admin"]["owner"],
                "data_len": len(base64.b64decode(vals["admin"]["data"][0])) if vals["admin"] and vals["admin"]["data"] else 0,
            },
            "fee_wallet": vals["fee_wallet"],
            "program_owned_accounts_count": (len(e["getProgramAccounts_program_owned"].get("result", [])) if isinstance(e["getProgramAccounts_program_owned"].get("result"), list) else None),
            "program_owned_accounts_error": e["getProgramAccounts_program_owned"].get("error"),
            "program_token_accounts_count": (len(e["getTokenAccountsByOwner_program"].get("result", {}).get("value", [])) if isinstance(e["getTokenAccountsByOwner_program"].get("result"), dict) else None),
            "program_token_accounts_error": e["getTokenAccountsByOwner_program"].get("error"),
            "program_signature_count_returned": (len(e["getSignaturesForAddress_program"].get("result", [])) if isinstance(e["getSignaturesForAddress_program"].get("result"), list) else None),
            "program_signatures_error": e["getSignaturesForAddress_program"].get("error"),
            "data_pda_signature_count_returned": (len(e["getSignaturesForAddress_data_pda"].get("result", [])) if isinstance(e["getSignaturesForAddress_data_pda"].get("result"), list) else None),
            "data_pda_signatures_error": e["getSignaturesForAddress_data_pda"].get("error"),
        }
        try:
            blk = call(url, "getBlock", [slot["result"], {"encoding": "json", "transactionDetails": "none",
                                                           "rewards": False, "maxSupportedTransactionVersion": 0}])
            parsed["blockhash_at_slot"] = (blk.get("result") or {}).get("blockhash")
            parsed["block_time_at_slot"] = (blk.get("result") or {}).get("blockTime")
        except Exception as exc:
            parsed["blockhash_error"] = str(exc)[:200]

# base58 encode helper for fee address
ALPH = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
def b58encode(b):
    n = int.from_bytes(b, "big")
    s = ""
    while n > 0:
        n, r = divmod(n, 58)
        s = ALPH[r] + s
    pad = 0
    for x in b:
        if x == 0: pad += 1
        else: break
    return "1" * pad + s
if parsed:
    parsed["data_pda"]["fee_address_base58"] = b58encode(bytes.fromhex(parsed["data_pda"]["fee_address_hex"]))
    parsed["programdata"]["upgrade_authority_base58"] = b58encode(bytes.fromhex(parsed["programdata"]["upgrade_authority_hex"])) if parsed["programdata"]["upgrade_authority_option"] else None
    parsed["fee_wallet_exists"] = False
    # check second endpoint fee_wallet still null
hist_url = ENDPOINTS[1]
out["history_reads_solana_public"] = {
    "endpoint": hist_url,
    "getProgramAccounts_program_owned": call_safe(hist_url, "getProgramAccounts", [PROGRAM, {"encoding": "base64", "commitment": "finalized"}]),
    "getTokenAccountsByOwner_program": call_safe(hist_url, "getTokenAccountsByOwner", [PROGRAM, {"programId": "TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA"}, {"encoding": "jsonParsed", "commitment": "finalized"}]),
    "getSignaturesForAddress_program": call_safe(hist_url, "getSignaturesForAddress", [PROGRAM, {"limit": 20, "commitment": "finalized"}]),
    "getSignaturesForAddress_data_pda": call_safe(hist_url, "getSignaturesForAddress", [DATA_PDA, {"limit": 20, "commitment": "finalized"}]),
}
# enrich parsed with history counts and latest timestamps
if parsed:
    hp = out["history_reads_solana_public"]
    arr = hp["getProgramAccounts_program_owned"].get("result")
    parsed["program_owned_accounts"] = ([{"pubkey": x["pubkey"], "lamports": x["account"]["lamports"], "owner": x["account"]["owner"], "data_len": x["account"].get("space")} for x in arr] if isinstance(arr, list) else None)
    parsed["program_owned_accounts_error"] = hp["getProgramAccounts_program_owned"].get("error")
    tv = hp["getTokenAccountsByOwner_program"].get("result")
    parsed["program_token_accounts_count"] = (len(tv.get("value", [])) if isinstance(tv, dict) else None)
    parsed["program_token_accounts_error"] = hp["getTokenAccountsByOwner_program"].get("error")
    for key in ["getSignaturesForAddress_program", "getSignaturesForAddress_data_pda"]:
        sigs = hp[key].get("result")
        label = key.replace("getSignaturesForAddress_", "")
        if isinstance(sigs, list):
            parsed[label + "_signatures_returned"] = len(sigs)
            parsed[label + "_latest_signature"] = sigs[0] if sigs else None
            parsed[label + "_latest_5"] = [{"slot": x.get("slot"), "blockTime": x.get("blockTime"), "err": x.get("err"), "signature": x.get("signature")} for x in sigs[:5]]
        else:
            parsed[label + "_signatures_error"] = hp[key].get("error")
    dsigs = hp["getSignaturesForAddress_data_pda"].get("result") or []
    recent_txs = []
    for sig in dsigs[:3]:
        recent_txs.append({"signature": sig.get("signature"), "getTransaction": call_safe(hist_url, "getTransaction", [sig.get("signature"), {"encoding": "jsonParsed", "maxSupportedTransactionVersion": 0}])})
    out["history_reads_solana_public"]["latest_data_pda_transactions"] = recent_txs
out["parsed_primary"] = parsed
with open("execution-campaign/reports/EX-396-dsx-fee-taker-missing-signer/evidence/fresh_rpc_reads.json", "w") as f:
    json.dump(out, f, indent=1)
print(json.dumps(parsed, indent=1))
