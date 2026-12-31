#!/usr/bin/env python3
"""Fresh live-state collector for EX-421 (Empyrean DAO, Aurora mainnet).
Read-only JSON-RPC calls pinned at PIN_BLOCK; writes raw request/response JSON.
No private keys, no key-bearing URLs."""
import json, os, hashlib, requests, datetime
from Crypto.Hash import keccak
from eth_abi import encode

RPC = "https://mainnet.aurora.dev"
PIN = 231435955
OUT = os.path.dirname(os.path.abspath(__file__))

def sel(sig):
    k = keccak.new(digest_bits=256); k.update(sig.encode()); return "0x" + k.hexdigest()[:8]

def enc(sig, types, args):
    return sel(sig) + encode(types, args).hex()

USDC = "0xB12BFcA5A55806AaF64E99521918A4bf0fC40802"
DEP  = "0xD6b8CB253FD756c9f8570b07867968E336D39619"
RD4  = "0x134DADF075cB331f22934D318D5D463C9c0Fb932"
RD3  = "0xE3dEcE49F7474234F8a6F87cF12DC90676Bd536C"
RD1  = "0xf1f5F2292dE7D51Ce0a3a9Ac1C116E53B07a1Ecc"
RD2  = "0xcA1789B31CdF4536c49E5c82963236387c5D7488"
EMPYR = "0xE9F226a228Eb58d408FdB94c3ED5A18AF6968fE1"
SEMPYR = "0x983945a8bA4480a93cF19d3a0b0968728BE0cAE9"
TLP  = "0x6e46c69FE35eF5BB78D7f35d92645C74245a6567"
ATT  = "0x000000000000000000000000000000000000bEEF"

raw_log = []
def rpc(label, method, params):
    payload = {"jsonrpc":"2.0","id":len(raw_log)+1,"method":method,"params":params}
    r = requests.post(RPC, json=payload, timeout=60)
    try:
        resp = r.json()
    except Exception:
        resp = {"_http_status": r.status_code, "_text": r.text[:2000]}
    raw_log.append({"label":label,"request":payload,"response":resp,"http_status":r.status_code})
    return resp

def call(label, to, data, block=PIN):
    return rpc(label, "eth_call", [{"to":to,"data":data}, hex(block)])

def write(name, obj):
    with open(os.path.join(OUT, name), "w") as f:
        json.dump(obj, f, indent=1)

# 1. Pin block header + chain id + gas
blk = rpc("pin_block_header", "eth_getBlockByNumber", [hex(PIN), False])
write("pin_block_raw.json", blk)
chain = rpc("chain_id", "eth_chainId", [])
gas = rpc("gas_price", "eth_gasPrice", [])
write("gas_fresh.json", {"pin_block":PIN,"eth_chainId":chain,"eth_gasPrice":gas})

# 2. codes and storage
addrs = {"USDC":USDC,"DEPLOYER":DEP,"RD4":RD4,"RD3":RD3,"RD1":RD1,"RD2":RD2,"EMPYR":EMPYR,"SEMPYR":SEMPYR,"TLP":TLP}
codes = {}
for name,a in addrs.items():
    resp = rpc("getCode_"+name, "eth_getCode", [a, hex(PIN)])
    code = resp.get("result","0x")
    b = bytes.fromhex(code[2:]) if code.startswith("0x") else b""
    codes[name] = {"address":a,"code_bytes":len(b),"keccak256":"0x"+keccak.new(digest_bits=256, data=b).hexdigest(),"sha256":hashlib.sha256(b).hexdigest()}
write("code_hashes_fresh.json", codes)
slots = {}
for i in range(5):
    slots[str(i)] = rpc("RD4_storage_slot_"+str(i), "eth_getStorageAt", [RD4, hex(i), hex(PIN)])
write("rd4_storage_fresh.json", slots)

# 3. state reads
calls = []
def add(label, to, sig, types=None, args=None):
    data = sel(sig) if types is None else enc(sig, types, args)
    calls.append((label, to, data))

add("USDC.balanceOf(DEP)", USDC, "balanceOf(address)", ["address"], [DEP])
add("USDC.balanceOf(EMPYR)", USDC, "balanceOf(address)", ["address"], [EMPYR])
add("USDC.balanceOf(TLP)", USDC, "balanceOf(address)", ["address"], [TLP])
add("USDC.balanceOf(RD4)", USDC, "balanceOf(address)", ["address"], [RD4])
add("USDC.balanceOf(ATT)", USDC, "balanceOf(address)", ["address"], [ATT])
add("USDC.allowance(DEP,RD4)", USDC, "allowance(address,address)", ["address","address"], [DEP, RD4])
add("USDC.decimals", USDC, "decimals()")
add("USDC.symbol", USDC, "symbol()")
add("EMPYR.balanceOf(TLP)", EMPYR, "balanceOf(address)", ["address"], [TLP])
add("EMPYR.balanceOf(DEP)", EMPYR, "balanceOf(address)", ["address"], [DEP])
add("EMPYR.balanceOf(ATT)", EMPYR, "balanceOf(address)", ["address"], [ATT])
add("EMPYR.totalSupply", EMPYR, "totalSupply()")
add("EMPYR.decimals", EMPYR, "decimals()")
add("EMPYR.owner", EMPYR, "owner()")
add("EMPYR.vault", EMPYR, "vault()")
add("EMPYR.allowance(DEP,RD4)", EMPYR, "allowance(address,address)", ["address","address"], [DEP, RD4])
add("TLP.getReserves", TLP, "getReserves()")
add("TLP.token0", TLP, "token0()")
add("TLP.token1", TLP, "token1()")
add("TLP.totalSupply", TLP, "totalSupply()")
add("RD4.owner", RD4, "owner()")
add("RD4.pendingOwner", RD4, "pendingOwner()")
add("RD4.EMPYR_balance", EMPYR, "balanceOf(address)", ["address"], [RD4])
add("EMPYR.USDC_balance_token", USDC, "balanceOf(address)", ["address"], [EMPYR])
add("Treasury.manager", "0x4606f4e6D43d501b86Fc583f44ae27097A1F9EA7", "manager()")
add("Treasury.USDC_bal", USDC, "balanceOf(address)", ["address"], ["0x4606f4e6D43d501b86Fc583f44ae27097A1F9EA7"])

reads = []
for label,to,data in calls:
    resp = rpc(label, "eth_call", [{"to":to,"data":data}, hex(PIN)])
    reads.append({"label":label,"to":to,"data":data,"response":resp})
write("state_reads_raw.json", reads)

# 4. math: pair exact-out max and minimal input, RD4 payout math
# reserves from raw results parsed later; hardcode expected fresh values only for cross-check
from web3 import Web3
w3 = Web3()
def dec_uint(resp):
    if not resp or "result" not in resp or resp["result"] in (None,"0x"): return None
    return int(resp["result"],16)
by = {x["label"]: dec_uint(x["response"]) for x in reads}
r_usdc = by["TLP.getReserves"]  # packed call returns 3 words, raw hex int will be huge; decode separately below
# decode getReserves tuple via eth_abi
from eth_abi import decode
res_raw = bytes.fromhex(reads[15-0]["response"]["result"][2:]) if False else None
# find getReserves response
gr = [x for x in reads if x["label"]=="TLP.getReserves"][0]["response"]["result"]
r0, r1, ts = decode(["uint112","uint112","uint32"], bytes.fromhex(gr[2:]))
# UniswapV2 getAmountIn formula (0.3% fee)
def get_amount_in(amount_out, reserve_in, reserve_out):
    if amount_out == 0 or amount_out >= reserve_out: return None
    return (reserve_in * amount_out * 1000) // ((reserve_out - amount_out) * 997) + 1
def get_amount_out(amount_in, reserve_in, reserve_out):
    amount_in_fee = amount_in * 997
    return (amount_in_fee * reserve_out) // (reserve_in * 1000 + amount_in_fee)
dep_usdc = by["USDC.balanceOf(DEP)"]
allow = by["USDC.allowance(DEP,RD4)"]
mult = int(slots["4"]["result"],16)
max_payout_balance = dep_usdc
# max EMPYR amount that yields payout <= deployer balance
# out = floor(amount * mult / 1e21)
max_empr_for_balance = ((dep_usdc + 1) * 10**21 - 1) // mult  # largest amount whose floor*mult <= dep? check
# compute floor at max and adjust
def payout(a): return a * mult // 10**21
amt = max_empr_for_balance
while payout(amt) > dep_usdc: amt -= 1
while payout(amt+1) <= dep_usdc: amt += 1
max_empr_for_balance = amt
in_for_max = get_amount_in(max_empr_for_balance, r0, r1)
# dossier size 49,979,207
dossier_empr_out = 49979207
in_dossier_out = get_amount_in(dossier_empr_out, r0, r1)
max_empr_for_4 = get_amount_out(4, r0, r1)
math = {
  "pin_block": PIN,
  "reserves": {"USDC_raw": r0, "EMPYR_raw": r1, "blockTimestampLast": ts},
  "deployer_usdc_raw": dep_usdc,
  "allowance_raw": allow,
  "rd4_multiplier_slot4": mult,
  "rd4_formula": "out = floor(amount_EMPYR_raw * slot4 / 1e21)",
  "payout_for_dossier_49979207": payout(dossier_empr_out),
  "input_usdc_for_dossier_49979207": in_dossier_out,
  "max_empr_out_for_4_raw_usdc": max_empr_for_4,
  "payout_for_max_out_with_4_raw_usdc": payout(max_empr_for_4),
  "max_empr_for_deployer_balance": max_empr_for_balance,
  "input_usdc_for_max_empr": in_for_max,
  "max_payout_capped_by_deployer": payout(max_empr_for_balance),
}
write("swap_math_fresh.json", math)

# 5. flashloan provider code existence on Aurora
providers = {
 "AaveV3Pool": "0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2",
 "AaveV3AddressesProvider": "0x2f39d218133AFaB8F2B819B1066c7E434Ad94E9e",
 "AaveV2LendingPool": "0x7d2768dE32b0b80b7a3454c06BdAc94A69DdC7A9",
 "BalancerV2Vault": "0xBA12222222228d8Ba445958a75a0704d566BF2C8",
 "UniswapV3Factory": "0x1F98431c8aD98523631AE4a59f267346ea31F984",
 "MorphoBlue": "0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb",
 "EulerEVault": "0x27182842E098f60e3D576794A5bFFb0777E025d3"
}
fl = {}
for n,a in providers.items():
    c = rpc("getCode_fl_"+n, "eth_getCode", [a, hex(PIN)])
    code = c.get("result","0x")
    fl[n] = {"address":a,"code_bytes":(len(code)-2)//2 if code.startswith("0x") else 0,"response":c}
# TLP pair itself supports V2 flash swap; record reserves as liquidity
fl["TrisolarisTLP_pair_flashswap"] = {"address":TLP,"code_bytes":codes["TLP"]["code_bytes"],"USDC_reserve_raw":r0,"note":"UniswapV2-style pair supports swap(amount0Out,amount1Out,to,data) flash swap; USDC reserve 78,806 raw ($0.0788), sufficient for 4 raw; 0.3% fee"}
write("flashloan_providers_fresh.json", fl)

# 6. prices raw
px = requests.get("https://coins.llama.fi/prices/current/coingecko:ethereum,coingecko:usd-coin", timeout=30)
write("prices_fresh.json", {"url":"https://coins.llama.fi/prices/current/coingecko:ethereum,coingecko:usd-coin","response_json":px.json(),"http_status":px.status_code})

# 7. full raw RPC log
write("all_rpc_raw.json", raw_log)
print("done pin", PIN, "block", blk.get("result",{}).get("number"))
print(json.dumps(math, indent=1))
