#!/usr/bin/env python3
"""Read-only live state re-derivation for EX-430 UnusDao on BSC.
No signing/broadcast. Saves raw JSON-RPC and decoded values.
"""
import json, os, sys, time, datetime
import requests
from eth_abi import encode as abi_encode, decode as abi_decode
from eth_utils import keccak, to_checksum_address

RPC = "https://bsc-rpc.publicnode.com"
ARCHIVE_RPC = "https://bsc-mainnet.public.blastapi.io"
OUT = os.path.dirname(os.path.abspath(__file__))
SEL = lambda sig: keccak(text=sig)[:4]

raw_log = []
_decoded = {}


def rpc(method, params, tag=None, url=None):
    payload = {"jsonrpc": "2.0", "id": len(raw_log) + 1, "method": method, "params": params}
    u = url or RPC
    last = None
    for attempt in range(4):
        try:
            r = requests.post(u, json=payload, timeout=30)
            if r.status_code in (403, 429, 500, 502, 503, 504):
                last = f"HTTP {r.status_code}"
                time.sleep(1.5 * (attempt + 1))
                continue
            r.raise_for_status()
            resp = r.json()
            break
        except Exception as e:
            last = str(e)
            time.sleep(1.5 * (attempt + 1))
    else:
        raise RuntimeError(f"rpc failed {method} {tag}: {last}")
    raw_log.append({"tag": tag, "request": payload, "response": resp})
    if "error" in resp:
        return None, resp["error"]
    return resp.get("result"), None


def call(to, sig, in_types=(), out_types=(), args=(), block="latest", tag=None):
    data = "0x" + (SEL(sig) + abi_encode(list(in_types), list(args))).hex()
    res, err = rpc("eth_call", [{"to": to, "data": data}, hex(block)], tag=tag or sig)
    if err:
        return {"ok": False, "error": err}
    raw = bytes.fromhex(res[2:])
    try:
        vals = abi_decode(list(out_types), raw)
        if len(vals) == 1:
            vals = vals[0]
        else:
            vals = list(vals)
        return {"ok": True, "value": vals, "raw": res}
    except Exception as e:
        return {"ok": True, "raw": res, "decode_error": str(e)}


def plain_call(to, sig, args=(), block="latest", tag=None, out_types=()):
    data = "0x" + (SEL(sig) + (abi_encode([t for t in args[0]], args[1]) if args else b"")).hex() if args else "0x" + SEL(sig).hex()
    res, err = rpc("eth_call", [{"to": to, "data": data}, hex(block)], tag=tag or sig)
    if err:
        return {"ok": False, "error": err}
    if out_types:
        vals = abi_decode(list(out_types), bytes.fromhex(res[2:]))
        return {"ok": True, "value": vals[0] if len(vals) == 1 else list(vals), "raw": res}
    return {"ok": True, "raw": res}


def calldata(sig, types=(), args=()):
    return "0x" + (SEL(sig) + (abi_encode(list(types), list(args)) if types else b"")).hex()


def decode_call(to, sig, out_types, in_types=(), args=(), block="latest", url=None):
    data = calldata(sig, in_types, args)
    res, err = rpc("eth_call", [{"to": to, "data": data}, hex(block)], tag=f"{sig}@{to[:8]}@{block}", url=url)
    if err:
        return {"ok": False, "error": err}
    vals = abi_decode(list(out_types), bytes.fromhex(res[2:]))
    return {"ok": True, "value": vals[0] if len(vals) == 1 else list(vals), "raw": res}


UDO = "0xB91Ec4F9D7D12A1aC145A7Ae3b78AFb45856C9c8"
SUDO = "0x76D91700CE49968DC314a23287343Ed9A0571eD0"
TREASURY = "0x01CDdb5C0986B8521F93A9A5C6d84D6994a82742"
TREASURY_IMPL = "0x55A615bc01Cf6BE93db8879fcC1d77953EdF5b35"
OLD_IMPL = "0x70A47eAb0104e11bF38bbBbc68f6Ba8D5813560c"
STAKING = "0xC34AF465Aac5928afec7e3642BD8Ca7873a7F2b2"
STAKING_IMPL = "0xcd975a784dF35fF73AE659EEBA71981E76f1675e"
DISTRIBUTOR = "0x9788E7Cbd9Ae8138D0EEE170ecBb67B09dcb0573"
DISTRIBUTOR_IMPL = "0x5cb9377975875F29c4cae735C98d8852E82b30a8"
PAIR1 = "0x1F9E3432a89E53dA95AC85c76CCb129841166e69"
PAIR2 = "0x364952dC20b5720b7fd3e73141cF6A85d9af8643"
BUSD = "0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56"
WBNB = "0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c"
USDT = "0x55d398326f99059fF775485246999027B3197955"
USDC = "0x8AC76a51cc950d9822D68b83fE1Ad97B32Cd580d"
CAKE = "0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82"
WBNB_BUSD = "0x58F876857a02D6762E0101bb5C46A8c1ED44Dc16"

FACTORIES = {
    "BiswapV2": "0x858E3312ed3A876947EA49d572A7C42DE08af7EE",
    "PancakeV2": "0xca143ce32fe78f1f7019d7d551a6402fC5350c73",
    "ApeSwap": "0x0841BD0B734E4F5853f0dD8d7Ea041c241fb0Da6",
    "BakerySwap": "0x01bF7C66c6BD861915CdaaE475042d3c4BaE16A7",
    "PancakeV3Factory": "0x0BFbCF9fa4f9C56B0F40a671Ad40E0805A091865",
}
LENDING_VENUES = {
    "AaveV3Pool_BSC": "0x6807dc923806fE8Fd134338EABCA509979a7e0cB",
    "BalancerVault_BSC": "0xBA12222222228d8Ba445958a75a0704d566BF2C8",
    "VenusComptroller": "0xfD36E2c2a6789Db23113685031d7F16329158384",
    "DODO_Proxy": "0xa356867fDCEa8e71AEaF87805808803806231FdC",
}
OTHER_ADDRS = {
    "TreasuryOldImpl": OLD_IMPL,
    "Pair2": PAIR2,
    "WBNB_BUSD": WBNB_BUSD,
    "USDT": USDT,
    "USDC": USDC,
    "WBNB": WBNB,
}
for k, v in LENDING_VENUES.items():
    OTHER_ADDRS[k] = v
for k, v in FACTORIES.items():
    OTHER_ADDRS[k] = v

IMPL_SLOT = "0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"

out = {"rpc": RPC, "generated_at_utc": datetime.datetime.now(datetime.UTC).isoformat()}

# 1. chain + latest block
chain_id, _ = rpc("eth_chainId", [], "chainId")
gas_price, _ = rpc("eth_gasPrice", [], "gasPrice")
lat, _ = rpc("eth_getBlockByNumber", ["latest", False], "latest_block")
pin_num = int(lat["number"], 16)
out["chain_id"] = int(chain_id, 16)
out["gas_price_wei"] = int(gas_price, 16)
out["latest_block"] = {
    "number": pin_num,
    "hash": lat["hash"],
    "parentHash": lat["parentHash"],
    "timestamp": int(lat["timestamp"], 16),
    "timestamp_iso": datetime.datetime.fromtimestamp(int(lat["timestamp"], 16), datetime.UTC).isoformat(),
    "gasLimit": int(lat["gasLimit"], 16),
    "baseFeePerGas": int(lat["baseFeePerGas"], 16) if lat.get("baseFeePerGas") else None,
}

# dossier old pin header
old, _ = rpc("eth_getBlockByNumber", [hex(142437000), False], "dossier_block")
if old:
    out["dossier_block"] = {
        "number": 142437000,
        "hash": old["hash"],
        "timestamp": int(old["timestamp"], 16),
        "timestamp_iso": datetime.datetime.fromtimestamp(int(old["timestamp"], 16), datetime.UTC).isoformat(),
        "gasLimit": int(old["gasLimit"], 16),
    }
else:
    out["dossier_block"] = None

# recent block timing sample
recent = []
for d in (1, 100, 1000):
    b, _ = rpc("eth_getBlockByNumber", [hex(pin_num - d), False], f"block-{d}")
    if b:
        recent.append({"delta": d, "number": pin_num - d, "timestamp": int(b["timestamp"], 16), "hash": b["hash"]})
out["recent_block_sample"] = recent
if len(recent) >= 2:
    latest_ts = out["latest_block"]["timestamp"]
    oldest_ts = recent[-1]["timestamp"]
    out["seconds_per_block_approx"] = (latest_ts - oldest_ts) / 1000.0

# 2. code hashes
codes = {}
all_addrs = {
    "UDO": UDO, "sUDO": SUDO, "Treasury": TREASURY, "TreasuryImpl": TREASURY_IMPL,
    "TreasuryOldImpl": OLD_IMPL, "Staking": STAKING, "StakingImpl": STAKING_IMPL,
    "Distributor": DISTRIBUTOR, "DistributorImpl": DISTRIBUTOR_IMPL,
    "Pair1": PAIR1, "Pair2": PAIR2, "BUSD": BUSD, "WBNB": WBNB,
}
for name, addr in all_addrs.items():
    code, _ = rpc("eth_getCode", [addr, hex(pin_num)], f"code-{name}")
    b = bytes.fromhex(code[2:]) if code and code != "0x" else b""
    codes[name] = {"address": addr, "size": len(b), "keccak256": "0x" + keccak(b).hex() if b else None, "raw": code}
out["codes"] = codes

# proxy implementation slots
impls = {}
for name, addr in {"Treasury": TREASURY, "Staking": STAKING, "Distributor": DISTRIBUTOR}.items():
    val, err = rpc("eth_getStorageAt", [addr, IMPL_SLOT, hex(pin_num)], f"impl-slot-{name}")
    impls[name] = {"slot": IMPL_SLOT, "raw": val, "implementation": "0x" + val[-40:] if val and int(val, 16) else None}
out["proxy_implementations"] = impls

# 3. token state
tokens = {}
tokens["UDO_totalSupply"] = decode_call(UDO, "totalSupply()", ["uint256"], block=pin_num)
tokens["UDO_decimals"] = decode_call(UDO, "decimals()", ["uint8"], block=pin_num)
tokens["UDO_owner"] = decode_call(UDO, "owner()", ["address"], block=pin_num)
tokens["UDO_balanceOf_Staking"] = decode_call(UDO, "balanceOf(address)", ["uint256"], ["address"], [STAKING], block=pin_num)
tokens["UDO_balanceOf_Pair1"] = decode_call(UDO, "balanceOf(address)", ["uint256"], ["address"], [PAIR1], block=pin_num)
tokens["UDO_balanceOf_Pair2"] = decode_call(UDO, "balanceOf(address)", ["uint256"], ["address"], [PAIR2], block=pin_num)
tokens["UDO_balanceOf_Treasury"] = decode_call(UDO, "balanceOf(address)", ["uint256"], ["address"], [TREASURY], block=pin_num)
tokens["sUDO_totalSupply"] = decode_call(SUDO, "totalSupply()", ["uint256"], block=pin_num)
tokens["sUDO_balanceOf_Staking"] = decode_call(SUDO, "balanceOf(address)", ["uint256"], ["address"], [STAKING], block=pin_num)
tokens["sUDO_circulatingSupply"] = decode_call(SUDO, "circulatingSupply()", ["uint256"], block=pin_num)
tokens["sUDO_index"] = decode_call(SUDO, "index()", ["uint256"], block=pin_num)
tokens["sUDO_stakingContract"] = decode_call(SUDO, "stakingContract()", ["address"], block=pin_num)
tokens["sUDO_owner"] = decode_call(SUDO, "owner()", ["address"], block=pin_num)
out["tokens"] = tokens

# 4. staking state
staking = {}
staking["epoch"] = decode_call(STAKING, "epoch()", ["uint256", "uint256", "uint256", "uint256"], block=pin_num)
staking["UDO"] = decode_call(STAKING, "UDO()", ["address"], block=pin_num)
staking["sUDO"] = decode_call(STAKING, "sUDO()", ["address"], block=pin_num)
staking["distributor"] = decode_call(STAKING, "distributor()", ["address"], block=pin_num)
staking["warmupPeriod"] = decode_call(STAKING, "warmupPeriod()", ["uint256"], block=pin_num)
staking["warmupContract"] = decode_call(STAKING, "warmupContract()", ["address"], block=pin_num)
staking["owner"] = decode_call(STAKING, "owner()", ["address"], block=pin_num)
staking["contractBalance"] = decode_call(STAKING, "contractBalance()", ["uint256"], block=pin_num)
staking["totalBonus"] = decode_call(STAKING, "totalBonus()", ["uint256"], block=pin_num)
out["staking"] = staking

# 5. distributor state
dist = {}
dist["UDO"] = decode_call(DISTRIBUTOR, "UDO()", ["address"], block=pin_num)
dist["treasury"] = decode_call(DISTRIBUTOR, "treasury()", ["address"], block=pin_num)
dist["epochLength"] = decode_call(DISTRIBUTOR, "epochLength()", ["uint256"], block=pin_num)
dist["nextEpochBlock"] = decode_call(DISTRIBUTOR, "nextEpochBlock()", ["uint256"], block=pin_num)
dist["owner"] = decode_call(DISTRIBUTOR, "owner()", ["address"], block=pin_num)
dist["info0"] = decode_call(DISTRIBUTOR, "info(uint256)", ["uint256", "address"], ["uint256"], [0], block=pin_num)
dist["info1"] = decode_call(DISTRIBUTOR, "info(uint256)", ["uint256", "address"], ["uint256"], [1], block=pin_num)
dist["adjustments0"] = decode_call(DISTRIBUTOR, "adjustments(uint256)", ["bool", "uint256", "uint256"], ["uint256"], [0], block=pin_num)
dist["nextRewardAt_200"] = decode_call(DISTRIBUTOR, "nextRewardAt(uint256)", ["uint256"], ["uint256"], [200], block=pin_num)
dist["nextRewardFor_Staking"] = decode_call(DISTRIBUTOR, "nextRewardFor(address)", ["uint256"], ["address"], [STAKING], block=pin_num)
out["distributor"] = dist

# 6. treasury state
tr = {}
tr["UDO"] = decode_call(TREASURY, "UDO()", ["address"], block=pin_num)
tr["sUDO"] = decode_call(TREASURY, "sUDO()", ["address"], block=pin_num)
tr["totalReserves"] = decode_call(TREASURY, "totalReserves()", ["uint256"], block=pin_num)
tr["totalDebt"] = decode_call(TREASURY, "totalDebt()", ["uint256"], block=pin_num)
tr["excessReserves"] = decode_call(TREASURY, "excessReserves()", ["uint256"], block=pin_num)
tr["owner"] = decode_call(TREASURY, "owner()", ["address"], block=pin_num)
tr["isRewardManager_Distributor"] = decode_call(TREASURY, "isRewardManager(address)", ["bool"], ["address"], [DISTRIBUTOR], block=pin_num)
tr["isRewardManager_attacker"] = decode_call(TREASURY, "isRewardManager(address)", ["bool"], ["address"], ["0x000000000000000000000000000000000000bEEF"], block=pin_num)
tr["isReserveManager_Distributor"] = decode_call(TREASURY, "isReserveManager(address)", ["bool"], ["address"], [DISTRIBUTOR], block=pin_num)
tr["blocksNeededForQueue"] = decode_call(TREASURY, "blocksNeededForQueue()", ["uint256"], block=pin_num)
out["treasury"] = tr

# 7. pairs and reserves
pairs = {}
for name, addr in {"Pair1": PAIR1, "Pair2": PAIR2, "WBNB_BUSD": WBNB_BUSD}.items():
    d = {}
    d["token0"] = decode_call(addr, "token0()", ["address"], block=pin_num)
    d["token1"] = decode_call(addr, "token1()", ["address"], block=pin_num)
    d["getReserves"] = decode_call(addr, "getReserves()", ["uint112", "uint112", "uint32"], block=pin_num)
    d["factory"] = decode_call(addr, "factory()", ["address"], block=pin_num)
    d["totalSupply"] = decode_call(addr, "totalSupply()", ["uint256"], block=pin_num)
    d["kLast"] = decode_call(addr, "kLast()", ["uint256"], block=pin_num)
    pairs[name] = d
out["pairs"] = pairs

# check pair2 token identities if any
# 8. factory lookups for UDO pairs
factory_pairs = {}
for fname, faddr in FACTORIES.items():
    if "V3" in fname:
        for fee in (100, 500, 2500, 10000):
            factory_pairs[f"{fname}_UDO_BUSD_{fee}"] = decode_call(faddr, "getPool(address,address,uint24)", ["address"], ["address", "address", "uint24"], [UDO, BUSD, fee], block=pin_num)
        continue
    for other_name, other in {"BUSD": BUSD, "WBNB": WBNB, "USDT": USDT, "USDC": USDC, "CAKE": CAKE, "sUDO": SUDO}.items():
        factory_pairs[f"{fname}_UDO_{other_name}"] = decode_call(faddr, "getPair(address,address)", ["address"], ["address", "address"], [UDO, other], block=pin_num)
out["factory_pairs"] = factory_pairs

# 9. UDO balances at lending venues / flashloan candidates
venues = {}
for name, addr in LENDING_VENUES.items():
    code, _ = rpc("eth_getCode", [addr, hex(pin_num)], f"code-{name}")
    venues[name] = {
        "address": addr,
        "has_code": bool(code and code != "0x"),
        "UDO_balance": decode_call(UDO, "balanceOf(address)", ["uint256"], ["address"], [addr], block=pin_num),
        "BUSD_balance": decode_call(BUSD, "balanceOf(address)", ["uint256"], ["address"], [addr], block=pin_num),
    }
out["lending_venues"] = venues

# 10. dossier-pin vs fresh key state at old block 142437000
oldstate = {}
oldstate["nextEpochBlock"] = decode_call(DISTRIBUTOR, "nextEpochBlock()", ["uint256"], block=142437000, url=ARCHIVE_RPC)
oldstate["epoch"] = decode_call(STAKING, "epoch()", ["uint256", "uint256", "uint256", "uint256"], block=142437000, url=ARCHIVE_RPC)
oldstate["UDO_totalSupply"] = decode_call(UDO, "totalSupply()", ["uint256"], block=142437000, url=ARCHIVE_RPC)
oldstate["Pair1_reserves"] = decode_call(PAIR1, "getReserves()", ["uint112", "uint112", "uint32"], block=142437000, url=ARCHIVE_RPC)
oldstate["Staking_UDO_balance"] = decode_call(UDO, "balanceOf(address)", ["uint256"], ["address"], [STAKING], block=142437000, url=ARCHIVE_RPC)
oldstate["sUDO_circulatingSupply"] = decode_call(SUDO, "circulatingSupply()", ["uint256"], block=142437000, url=ARCHIVE_RPC)
out["dossier_pin_state"] = oldstate

# 11. derived backlog counts
def num(res):
    if isinstance(res, dict) and res.get("ok") and not isinstance(res.get("value"), (list, dict)):
        return int(res["value"])
    return None

next_eb = num(dist["nextEpochBlock"])
if next_eb is not None:
    out["derived"] = {
        "pin_block": pin_num,
        "nextEpochBlock": next_eb,
        "epochLength": num(dist["epochLength"]),
        "backlog_calls_incl_stake_rebase_if_untouched": (pin_num - next_eb) // num(dist["epochLength"]) + 1 if pin_num >= next_eb else 0,
        "blocks_until_next_epoch": (next_eb + num(dist["epochLength"]) - pin_num),
        "stale_blocks": pin_num - next_eb,
    }
    ep = staking["epoch"].get("value")
    if isinstance(ep, list) and len(ep) == 4:
        out["derived"]["staking_epoch_length"] = ep[0]
        out["derived"]["staking_epoch_number"] = ep[1]
        out["derived"]["staking_epoch_endBlock"] = ep[2]
        out["derived"]["staking_epoch_distribute"] = ep[3]
        out["derived"]["claimable_extra_rebase_calls"] = (pin_num - ep[2]) // ep[0] + 1 if pin_num >= ep[2] else 0
    old_next = num(oldstate["nextEpochBlock"])
    if old_next is not None:
        out["derived"]["dossier_pin_backlog_calls"] = (142437000 - old_next) // 9600 + 1 if 142437000 >= old_next else 0
        out["derived"]["nextEpochBlock_at_dossier_pin"] = old_next
        out["derived"]["nextEpochBlock_unchanged_since_dossier"] = (old_next == next_eb)

# save
with open(os.path.join(OUT, "live_state_raw.json"), "w") as f:
    json.dump({"result": out, "rpc_log": raw_log}, f, indent=1)
with open(os.path.join(OUT, "live_state_decoded.json"), "w") as f:
    json.dump(out, f, indent=1)

print(json.dumps({k: out[k] for k in ["chain_id", "gas_price_wei", "latest_block", "dossier_block", "seconds_per_block_approx", "derived"]}, indent=2))
print("proxy implementations:", json.dumps(out["proxy_implementations"], indent=1))
print("code sizes/hashes:", json.dumps({k: {"size": v["size"], "keccak": v["keccak256"]} for k, v in out["codes"].items()}, indent=1))
print("tokens:", json.dumps({k: (v.get("value") if isinstance(v, dict) and "value" in v else v) for k, v in tokens.items()}, indent=1))
print("staking:", json.dumps({k: (v.get("value") if isinstance(v, dict) and "value" in v else v) for k, v in staking.items()}, indent=1))
print("dist:", json.dumps({k: (v.get("value") if isinstance(v, dict) and "value" in v else v) for k, v in dist.items()}, indent=1))
print("treasury:", json.dumps({k: (v.get("value") if isinstance(v, dict) and "value" in v else v) for k, v in tr.items()}, indent=1))
print("pairs:", json.dumps({k: {kk: (vv.get("value") if isinstance(vv, dict) and "value" in vv else vv) for kk, vv in v.items()} for k, v in pairs.items()}, indent=1))
print("factory_pairs nonzero:", json.dumps({k: v.get("value") for k, v in factory_pairs.items() if v.get("ok") and int(v["value"], 16) != 0}, indent=1))
print("venues:", json.dumps({k: {"has_code": v["has_code"], "UDO": v["UDO_balance"].get("value"), "BUSD": v["BUSD_balance"].get("value")} for k, v in venues.items()}, indent=1))
print("oldstate:", json.dumps({k: (v.get("value") if isinstance(v, dict) and "value" in v else v) for k, v in oldstate.items()}, indent=1))
