#!/usr/bin/env python3
"""Read-only fresh Solana mainnet state collector for EX-415 (Step Finance staking)."""
import base64, hashlib, json, time, urllib.request
from pathlib import Path
from solders.pubkey import Pubkey

RPC = "https://api.mainnet-beta.solana.com"
OUT = Path(__file__).resolve().parent
STEP = "StepAscQoEioFxxWGnh2sLBDFp9d8rvKz2Yp39iDpyT"
XSTEP = "xStpgUCss9piqeFUk2iLVcvJEGhAdJxJQuwLkXP555G"
STAKING = "Stk5NCWomVN3itaFjLu382u9ibb5jMSHEsh6CuhaGjB"
PROGRAMDATA = "CGAkmhCDXyzfAmfG7Jy3Hs6WgnH4ZXfJUM1UPS26LMBn"
VAULT = "ANYxxG365hutGYaTdtUQG8u2hC4dFX9mFHKuzy9ABQJi"
INC_ACC = "5ZUfV4HWzCBHWDqNBCaqcsEFwZoY1k1quniAXpLY7hZj"
VAULT_NESTED_ATA = "Ce8eFHvL71r67iVBNNjkS46YxzmCBP3QhqQKgCAHKCPP"
INCINERATOR = "1nc1nerator11111111111111111111111111111111"
SYS = "11111111111111111111111111111111"
FEE_WALLET = "5Cebzty8iwgAUx9jyfZVAT2iMvXBECLwEVgT6T8KYmvS"


def rpc(method, params, retry=6):
    for i in range(retry):
        try:
            req = urllib.request.Request(RPC, data=json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode(), headers={"content-type": "application/json"})
            with urllib.request.urlopen(req, timeout=90) as r:
                d = json.load(r)
            if "error" in d:
                raise RuntimeError(str(d["error"]))
            return d["result"]
        except Exception as e:
            if i == retry - 1:
                raise
            time.sleep(2 + i)


def main():
    genesis = rpc("getGenesisHash", [])
    slot0 = rpc("getSlot", [{"commitment": "confirmed"}])
    keys = [STAKING, PROGRAMDATA, STEP, XSTEP, VAULT, INC_ACC, VAULT_NESTED_ATA, FEE_WALLET]
    ma = rpc("getMultipleAccounts", [keys, {"encoding": "base64", "commitment": "confirmed"}])
    ctx_slot = ma["context"]["slot"]
    vals = ma["value"]
    accts = {}
    raw_b64 = {}
    for k, v in zip(keys, vals):
        if v is None:
            accts[k] = None
            continue
        raw = base64.b64decode(v["data"][0])
        entry = {"owner": v["owner"], "lamports": v["lamports"], "data_len": len(raw), "executable": v.get("executable")}
        if k == STEP:
            entry.update({"mint_decimals": raw[44], "mint_supply": str(int.from_bytes(raw[36:44], "little")), "mint_authority_opt": raw[0], "mint_authority": str(Pubkey.from_bytes(raw[4:36])) if raw[0] else None, "freeze_authority_opt": raw[46]})
        if k == XSTEP:
            entry.update({"mint_decimals": raw[44], "mint_supply": str(int.from_bytes(raw[36:44], "little")), "mint_authority_opt": raw[0], "mint_authority": str(Pubkey.from_bytes(raw[4:36])) if raw[0] else None, "freeze_authority_opt": raw[46]})
        if k in (VAULT, INC_ACC):
            entry.update({"token_mint": str(Pubkey.from_bytes(raw[0:32])), "token_owner": str(Pubkey.from_bytes(raw[32:64])), "token_amount": str(int.from_bytes(raw[64:72], "little")), "token_state": raw[108]})
        if k == STAKING:
            entry.update({"raw_hex": raw.hex()})
        if k == PROGRAMDATA:
            raw_b64["programdata"] = v["data"][0]
            entry.update({"tag": int.from_bytes(raw[:4], "little"), "deploy_slot": int.from_bytes(raw[4:12], "little"), "auth_opt": raw[12], "upgrade_authority": str(Pubkey.from_bytes(raw[13:45])) if raw[12] else None, "elf_size": len(raw) - 45, "elf_sha256": hashlib.sha256(raw[45:]).hexdigest()})
        accts[k] = entry

    inc_owned = rpc("getTokenAccountsByOwner", [INCINERATOR, {"mint": XSTEP}, {"encoding": "jsonParsed", "commitment": "confirmed"}])
    sys_owned = rpc("getTokenAccountsByOwner", [SYS, {"mint": XSTEP}, {"encoding": "jsonParsed", "commitment": "confirmed"}])
    # token vesting filtered program accounts at offset 32 = STEP
    try:
        tv_filter = rpc("getProgramAccounts", ["CChTq6PthWU82YZkbveA3WDf7s97BWhBK4Vx9bmsT743", {"encoding": "base64", "filters": [{"memcmp": {"offset": 32, "bytes": STEP}}], "commitment": "confirmed"}])
        tv_count = len(tv_filter)
        tv_err = None
    except Exception as e:
        tv_count = None
        tv_err = str(e)

    # sibling programs
    sib = {}
    for name, addr in [("staking", STAKING), ("compounder", "ScMpNpEQatFrV1JBQySx6h1cdMHhuvBBPNLDhHojtno"), ("reward_pool", "SRwd1XTVscKXu9nMU8f6MfEf9cAzGPmbMe69CFmHvAH"), ("token_vesting", "CChTq6PthWU82YZkbveA3WDf7s97BWhBK4Vx9bmsT743"), ("call_option_rewards", "TSTRWEbxZThF6gVguT9vjieShpJsC1Ln9PBARCnGzxv")]:
        a = rpc("getAccountInfo", [addr, {"encoding": "base64", "commitment": "confirmed"}])["value"]
        if a is None:
            sib[name] = {"address": addr, "exists": False}
            continue
        raw = base64.b64decode(a["data"][0])
        d = {"address": addr, "exists": True, "owner": a["owner"], "lamports": a["lamports"], "data_len": len(raw)}
        if raw[:4] == (2).to_bytes(4, "little"):
            pda = str(Pubkey.from_bytes(raw[4:36]))
            pd = rpc("getAccountInfo", [pda, {"encoding": "base64", "commitment": "confirmed"}])["value"]
            d["programdata"] = pda
            if pd is None:
                d["programdata_exists"] = False
            else:
                pdr = base64.b64decode(pd["data"][0])
                d.update({"programdata_exists": True, "deploy_slot": int.from_bytes(pdr[4:12], "little"), "upgrade_authority": str(Pubkey.from_bytes(pdr[13:45])) if pdr[12] else None, "elf_size": len(pdr) - 45, "elf_sha256": hashlib.sha256(pdr[45:]).hexdigest()})
        for sym, mint in [("STEP", STEP), ("xSTEP", XSTEP)]:
            try:
                owned = rpc("getTokenAccountsByOwner", [addr, {"mint": mint}, {"encoding": "jsonParsed", "commitment": "confirmed"}])
                d["token_accounts_owned_" + sym] = len(owned["value"])
            except Exception as e:
                d["token_accounts_owned_" + sym + "_error"] = str(e)
        sib[name] = d

    state = {
        "rpc": RPC,
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "genesis_hash": genesis,
        "slot_at_query": slot0,
        "state_context_slot": ctx_slot,
        "accounts": accts,
        "incinerator_xstep_accounts_raw": inc_owned,
        "system_xstep_accounts_raw": sys_owned,
        "token_vesting_program_accounts_with_STEP_at_offset32": {"count": tv_count, "error": tv_err},
        "sibling_programs": sib,
    }
    (OUT / "raw_solana_state.json").write_text(json.dumps(state, indent=1))
    (OUT / "siblings_state.json").write_text(json.dumps({"state_context_slot": ctx_slot, "siblings": sib, "token_vesting_STEP_accounts": {"count": tv_count, "error": tv_err}}, indent=1))
    print(json.dumps({"ctx_slot": ctx_slot, "genesis": genesis, "vault": accts[VAULT], "inc_acc": accts[INC_ACC], "xstep_mint": accts[XSTEP], "step_mint": accts[STEP], "nested": accts[VAULT_NESTED_ATA], "programdata": accts[PROGRAMDATA], "inc_owned_count": len(inc_owned["value"]), "sys_owned_count": len(sys_owned["value"]), "tv_count": tv_count}, indent=1))


if __name__ == "__main__":
    main()
