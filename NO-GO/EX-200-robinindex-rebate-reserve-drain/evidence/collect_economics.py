#!/usr/bin/env python3
"""Live exit-quote, gas/fee and price reads for EX-200 (read-only)."""
import json, os, time, requests
from eth_utils import keccak

RPC = os.environ.get("RH_RPC", "https://robinhood.drpc.org")
OUT = os.path.dirname(os.path.abspath(__file__))
ST = json.load(open(os.path.join(OUT, "live_state_pinned.json")))
PIN = ST["pin"]["block"]
BH = hex(PIN)

def rpc(method, params, url=None):
    return requests.post(url or RPC, json={"jsonrpc": "2.0", "id": 1, "method": method, "params": params}, timeout=40).json()
def sel(sig): return "0x" + keccak(text=sig).hex()[:8]
def enc_addr(a): return "0"*24 + a[2:].lower()
def enc_u(x): return hex(int(x))[2:].rjust(64, "0")
def call(to, data): return rpc("eth_call", [{"to": to, "data": data}, BH])

MSFT = "0xe93237C50D904957Cf27E7B1133b510C669c2e74"
NVDA = "0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC"
USDG = "0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168"
Q3 = "0x33e885ed0ec9bf04ecfb19341582aadcb4c8a9e7"
NI = "0x00000000000000000000000000000000000000C8"
FLASHBORROWER_BYTECODE = os.environ.get("FB_BYTECODE_PATH")

raw = {"pin": PIN, "pinned_at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}

# live ETH price
cg = requests.get("https://api.coingecko.com/api/v3/simple/price?ids=ethereum&vs_currencies=usd", timeout=25)
raw["coingecko_eth_usd_status"] = cg.status_code
raw["coingecko_eth_usd_raw"] = cg.json()

# Uniswap v3 QuoterV2 exact quotes (static tuple encoding)
sig_q = sel("quoteExactInputSingle((address,address,uint256,uint24,uint160))")
quotes = {}
for name, ti, to, amt, fee in [
    ("sell_leftover_msft_to_usdg", MSFT, USDG, 222135198852313, 3000),
    ("sell_all_out_msft_to_usdg", MSFT, USDG, 28055021813218398, 3000),
    ("buy_A_usdg_to_msft", USDG, MSFT, 12973000, 3000),
    ("buy_dust_usdg_to_nvda", USDG, NVDA, 100, 3000),
]:
    data = sig_q + enc_addr(ti) + enc_addr(to) + enc_u(amt) + enc_u(fee) + enc_u(0)
    quotes[name] = call(Q3, data)
raw["v3_quoterv2_quotes"] = quotes

# NodeInterface L1 gas component helper
def ni_l1(to, contract_creation, data_bytes):
    cd = (sel("gasEstimateL1Component(address,bool,bytes)") + enc_addr(to) + ("01" if contract_creation else "00").rjust(64, "0")
          + enc_u(0x60) + enc_u(len(data_bytes)) + data_bytes.hex().ljust(((len(data_bytes)+31)//32)*64, "0"))
    return rpc("eth_call", [{"to": NI, "data": cd}, BH])

raw["nodeinterface"] = {}
# deployment init bytecode from compiled FlashBorrower artifact (dummy placeholder if absent)
bc = bytes.fromhex((FLASHBORROWER_BYTECODE or "00"*100).removeprefix("0x"))
raw["flashborrower_creation_bytecode_len"] = len(bc)
raw["nodeinterface"]["deploy_flashborrower"] = ni_l1("0x0000000000000000000000000000000000000000", True, bc)
# run calldata: run(uint256,uint256,uint256) with A/B/0
A = (12_973_000_000_000_000_000 * 10**18) // 466103289240000000000
B = (100_000_000_000_000 * 10**18) // 141014881800000000000
run_cd = bytes.fromhex((sel("run(uint256,uint256,uint256)") + enc_u(A) + enc_u(B) + enc_u(0))[2:])
raw["run_calldata_hex"] = "0x" + run_cd.hex()
raw["A_msft_raw"] = A
raw["B_nvda_raw"] = B
raw["nodeinterface"]["run_tx"] = ni_l1("0x000000000000000000000000000000000000bEEF", False, run_cd)
# NVDA transfer calldata transfer(address,uint256)
tr_cd = bytes.fromhex((sel("transfer(address,uint256)") + enc_addr("0x000000000000000000000000000000000000bEEF") + enc_u(B))[2:])
raw["nodeinterface"]["nvda_transfer_tx"] = ni_l1("0x000000000000000000000000000000000000bEEF", False, tr_cd)
# MSFT->USDG swap tx calldata approximate (router call unknown; use 200 bytes as proxy)
raw["nodeinterface"]["swap_proxy_200b"] = ni_l1("0x000000000000000000000000000000000000bEEF", False, b"\x01"*200)

# decode quotes and compute
def u_hex(x): return int(x, 16)
def quote_out(q):
    if "result" not in q: return None
    h = q["result"][2:]
    return {"amountOut": int(h[:64], 16), "sqrtPriceX96After": int(h[64:128], 16),
            "initializedTicksCrossed": int(h[128:192], 16), "gasEstimate": int(h[192:256], 16)}
raw["v3_quotes_decoded"] = {k: quote_out(v) for k, v in quotes.items()}
with open(os.path.join(OUT, "economics_raw.json"), "w") as f:
    json.dump(raw, f, indent=2)
print(json.dumps({"pin": PIN, "eth_price": raw["coingecko_eth_usd_raw"],
                  "quotes": raw["v3_quotes_decoded"], "ni": raw["nodeinterface"],
                  "bytecode_len": len(bc), "A": A, "B": B}, indent=2))
