#!/usr/bin/env python3
"""Read-only live-state + liquidity collector for EX-272 (Ethereum mainnet).

Requires env: INFURA_API_KEY (Ethereum archive RPC used read-only).
Never writes the RPC URL/key to disk.
Outputs raw JSON-RPC calls/responses at PIN_BLOCK into this evidence directory.
"""
import hashlib
import json
import os
import time
import urllib.request
import urllib.parse
from eth_abi import encode, decode
from eth_utils import keccak

PIN = 26740042
BASE = os.path.dirname(os.path.abspath(__file__))
RPC = "https://mainnet.infura.io/v3/" + os.environ["INFURA_API_KEY"]

ADDRS = {
    "GNO": "0x6810e776880C02933D47DB1b9fc05908e5386b96",
    "SAFE": "0x0DA0C3e52C977Ed3cBc641fF02DD271c3ED55aFe",
    "MODULE_PROXY": "0x0d70332CEB7F3C94b061cda48327891E3449A9E1",
    "MODULE_IMPL": "0x6f628f0c3a3ff75c39cf310901f10d79692ed889",
    "ORACLE": "0x33aA365A53a4C9bA777fB5F450901a8EEF73F0A9",
    "ARBITRATOR": "0x5b7dD1E86623548AF054A4985F7fc8Ccbb554E2c",
    "DISB": "0xeC83f750adfe0e52A8b0DbA6eeB6be5Ba0beE535",
    "DUTCH": "0x1d0dcc8d8bcafa8e8502beaeef6cbd49d3affcdc",
    "DAO_MAIN": "0x458cD345B4C05e8DF39d0A07220feb4Ec19F5e6f",
    "DISB2": "0x604e4557e9020841f4e8eb98148de3d3cdea350c",
    "WETH": "0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2",
    "USDC": "0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48",
    "UNI_V2_PAIR": "0x3e8468f66d30Fc99F745481d4B383f89861702C6",
    "SUSHI_PAIR": "0x41328fdBA556c8C969418ccCcB077B7B8D932aA5",
    "UNI_V3_500": "0x2A05980A7A28Dc28275d1E061eCFd3C7da67B13C",
    "UNI_V3_3000": "0xf56D08221B5942C428Acc5De8f78489A97fC5599",
    "UNI_V3_10000": "0xa46466ad5507bE77Ff5aBDc27DF9dFeDA9bD7aee",
    "UNI_V3_GNO_USDC_10000": "0x1A207D9b40581e0F8b50F95E3Cc0E2142B60773F",
    "BALANCER_VAULT": "0xBA12222222228d8Ba445958a75a0704d566BF2C8",
    "AAVE_DATA_PROVIDER": "0x41393e5e337606dc3821075Af65AeE84D7688CBD",
    "UNI_V3_QUOTER_V2": "0x61fFE014bA17989E743c5F6cB21bF9697530B21e",
    "UNI_V2_FACTORY": "0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f",
    "SUSHI_FACTORY": "0xC0AEe478e3658e2610c5F7A4A2E1777cE9e4f2Ac",
    "UNI_V3_FACTORY": "0x1F98431c8aD98523631AE4a59f267346ea31F984",
    "MORPHO": "0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb",
}
_id = [0]

def rpc(method, params):
    _id[0] += 1
    body = json.dumps({"jsonrpc": "2.0", "id": _id[0], "method": method, "params": params}).encode()
    last = None
    for attempt in range(12):
        req = urllib.request.Request(RPC, data=body, headers={"Content-Type": "application/json"})
        try:
            time.sleep(0.08)
            return json.load(urllib.request.urlopen(req, timeout=60))
        except Exception as e:
            last = e
            time.sleep(min(2.0 + attempt * 0.8, 10.0))
    raise last

def sel(sig):
    return keccak(text=sig)[:4].hex()

calls_log = []

def call(name, to, sig, args=(), out_types=None, decode_names=None):
    data = "0x" + sel(sig) + (encode([a[1] for a in args], [a[0] for a in args]).hex() if args else "")
    payload = {"to": to, "data": data}
    try:
        res = rpc("eth_call", [payload, hex(PIN)])
        rec = {"name": name, "to": to, "sig": sig, "data": data, "block": hex(PIN), "raw_response": res}
        calls_log.append(rec)
        if "error" in res:
            return {"error": res["error"]}
        hx = res["result"]
        return {"raw": hx, "decoded": decode(out_types, bytes.fromhex(hx[2:])) if out_types else None}
    except Exception as e:
        rec = {"name": name, "to": to, "sig": sig, "data": data, "block": hex(PIN), "transport_error": str(e)}
        calls_log.append(rec)
        return {"error": str(e)}

def fmt(v):
    if isinstance(v, (list, tuple)):
        return [fmt(x) for x in v]
    if isinstance(v, bytes):
        return "0x" + v.hex()
    if isinstance(v, int):
        return v
    return str(v)

def main():
    head = rpc("eth_blockNumber", [])["result"]
    bh = rpc("eth_getBlockByNumber", [hex(PIN), False])["result"]
    latest = rpc("eth_getBlockByNumber", [head, False])["result"]
    assert int(bh["number"], 16) == PIN
    block_out = {
        "pin": {
            "number": int(bh["number"], 16),
            "hash": bh["hash"],
            "parentHash": bh["parentHash"],
            "timestamp": int(bh["timestamp"], 16),
            "timestamp_iso": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(int(bh["timestamp"], 16))),
            "baseFeePerGas": int(bh["baseFeePerGas"], 16),
            "gasLimit": int(bh["gasLimit"], 16),
            "gasUsed": int(bh["gasUsed"], 16),
            "miner": bh["miner"],
        },
        "saved_head_at_collection": {
            "number": int(latest["number"], 16),
            "hash": latest["hash"],
            "timestamp": int(latest["timestamp"], 16),
        },
    }
    json.dump(block_out, open(os.path.join(BASE, "block_header.json"), "w"), indent=1)

    # code hashes at pin
    code_out = {}
    for k, a in ADDRS.items():
        res = rpc("eth_getCode", [a, hex(PIN)])
        raw = bytes.fromhex(res["result"][2:])
        code_out[k] = {
            "address": a,
            "size": len(raw),
            "sha256": hashlib.sha256(raw).hexdigest(),
            "keccak256": "0x" + keccak(raw).hex(),
            "block": hex(PIN),
            "raw_code": res["result"],
        }
    json.dump(code_out, open(os.path.join(BASE, "code_hashes.json"), "w"), indent=1)

    st = {}
    def dec(r, label):
        if "error" in r:
            st[label] = {"error": r["error"]}
        else:
            st[label] = {"decoded": fmt(r["decoded"]), "raw": r["raw"]}

    dec(call("gno_totalSupply", ADDRS["GNO"], "totalSupply()", (), ["uint256"]), "gno_totalSupply")
    for label, a in [
        ("disb", ADDRS["DISB"]), ("safe", ADDRS["SAFE"]), ("dao_main", ADDRS["DAO_MAIN"]),
        ("disb2", ADDRS["DISB2"]), ("dutch", ADDRS["DUTCH"]), ("balancer", ADDRS["BALANCER_VAULT"]),
        ("morpho", ADDRS["MORPHO"]), ("uni_v2", ADDRS["UNI_V2_PAIR"]), ("uni_v3_1pct", ADDRS["UNI_V3_10000"]),
    ]:
        dec(call(f"gno_balance_{label}", ADDRS["GNO"], "balanceOf(address)", [(a, "address")], ["uint256"]), f"gno_balance_{label}")

    dec(call("safe_threshold", ADDRS["SAFE"], "getThreshold()", (), ["uint256"]), "safe_threshold")
    dec(call("safe_owners", ADDRS["SAFE"], "getOwners()", (), ["address[]"]), "safe_owners")
    dec(call("safe_nonce", ADDRS["SAFE"], "nonce()", (), ["uint256"]), "safe_nonce")
    dec(call("safe_modules", ADDRS["SAFE"], "getModulesPaginated(address,uint256)", [("0x0000000000000000000000000000000000000001", "address"), (20, "uint256")], ["address[]", "address"]), "safe_modules_page_from_1")
    dec(call("safe_getGuard", ADDRS["SAFE"], "getGuard()", (), ["address"]), "safe_getGuard")

    for fn in ["owner()", "avatar()", "target()", "oracle()", "template()", "minimumBond()", "questionTimeout()", "questionCooldown()", "answerExpiration()", "questionArbitrator()", "getGuard()"]:
        out = ["uint256"] if fn in ("template()", "minimumBond()") else (["uint32"] if fn in ("questionTimeout()", "questionCooldown()", "answerExpiration()") else ["address"])
        dec(call("module_" + fn, ADDRS["MODULE_PROXY"], fn, (), out), "module_" + fn)

    for fn in ["receiver()", "wallet()", "token()", "calcMaxWithdraw()", "withdrawnTokens()", "startDate()", "disbursementPeriod()"]:
        out = ["address"] if fn in ("receiver()", "wallet()", "token()") else ["uint256"]
        dec(call("disbursement_" + fn, ADDRS["DISB"], fn, (), out), "disbursement_" + fn)

    dec(call("oracle_token", ADDRS["ORACLE"], "token()", (), ["address"]), "oracle_token")
    dec(call("arbitrator_token", ADDRS["ARBITRATOR"], "token()", (), ["address"]), "arbitrator_token")

    # flashloan / pool state
    dec(call("aave_gno_reserve_tokens", ADDRS["AAVE_DATA_PROVIDER"], "getReserveTokensAddresses(address)", [(ADDRS["GNO"], "address")], ["address", "address", "address"]), "aave_gno_reserve_tokens")
    dec(call("balancer_flash_fee_pct", "0xce88686553686DA562CE7Cea497CE749DA109f9F", "getFlashLoanFeePercentage()", (), ["uint256"]), "balancer_flash_fee_pct")

    # pools
    pools = ["UNI_V2_PAIR", "SUSHI_PAIR", "UNI_V3_500", "UNI_V3_3000", "UNI_V3_10000", "UNI_V3_GNO_USDC_10000"]
    for p in pools:
        a = ADDRS[p]
        dec(call(f"{p}_token0", a, "token0()", (), ["address"]), f"{p}_token0")
        dec(call(f"{p}_token1", a, "token1()", (), ["address"]), f"{p}_token1")
        if "UNI_V3" in p:
            dec(call(f"{p}_fee", a, "fee()", (), ["uint24"]), f"{p}_fee")
            dec(call(f"{p}_liquidity", a, "liquidity()", (), ["uint128"]), f"{p}_liquidity")
            dec(call(f"{p}_slot0", a, "slot0()", (), ["uint160", "int24", "uint16", "uint16", "uint16", "uint8", "bool"]), f"{p}_slot0")
        else:
            dec(call(f"{p}_getReserves", a, "getReserves()", (), ["uint112", "uint112", "uint32"]), f"{p}_getReserves")
        dec(call(f"{p}_gno_balance", ADDRS["GNO"], "balanceOf(address)", [(a, "address")], ["uint256"]), f"{p}_gno_balance")
        dec(call(f"{p}_weth_balance", ADDRS["WETH"], "balanceOf(address)", [(a, "address")], ["uint256"]), f"{p}_weth_balance")
    dec(call("uni_v3_gno_usdc_usdc_balance", ADDRS["USDC"], "balanceOf(address)", [(ADDRS["UNI_V3_GNO_USDC_10000"], "address")], ["uint256"]), "uni_v3_gno_usdc_usdc_balance")

    # Uniswap V3 QuoterV2 quotes (non-view but eth_call works)
    q = ADDRS["UNI_V3_QUOTER_V2"]
    quotes = {}
    quote_specs = [
        ("buy_100_gno_1pct", "quoteExactOutputSingle((address,address,uint256,uint24,uint160))", [ADDRS["WETH"], ADDRS["GNO"], 100 * 10**18, 10000, 0], ["address", "address", "uint256", "uint24", "uint160"]),
        ("sell_1_gno_1pct", "quoteExactInputSingle((address,address,uint256,uint24,uint160))", [ADDRS["GNO"], ADDRS["WETH"], 1 * 10**18, 10000, 0], ["address", "address", "uint256", "uint24", "uint160"]),
        ("sell_100_gno_1pct", "quoteExactInputSingle((address,address,uint256,uint24,uint160))", [ADDRS["GNO"], ADDRS["WETH"], 100 * 10**18, 10000, 0], ["address", "address", "uint256", "uint24", "uint160"]),
        ("sell_1000_gno_1pct", "quoteExactInputSingle((address,address,uint256,uint24,uint160))", [ADDRS["GNO"], ADDRS["WETH"], 1000 * 10**18, 10000, 0], ["address", "address", "uint256", "uint24", "uint160"]),
        ("sell_100_gno_0p3pct", "quoteExactInputSingle((address,address,uint256,uint24,uint160))", [ADDRS["GNO"], ADDRS["WETH"], 100 * 10**18, 3000, 0], ["address", "address", "uint256", "uint24", "uint160"]),
    ]
    for label, sig, vals, types in quote_specs:
        tuple_type = "(" + ",".join(types) + ")"
        data = "0x" + sel(sig) + encode([tuple_type], [tuple(vals)]).hex()
        res = rpc("eth_call", [{"to": q, "data": data}, hex(PIN)])
        calls_log.append({"name": "quoter_" + label, "to": q, "sig": sig, "data": data, "block": hex(PIN), "raw_response": res})
        if "error" in res:
            quotes[label] = {"error": res["error"]}
        else:
            d = decode(["uint256", "uint160", "uint32", "uint256"], bytes.fromhex(res["result"][2:]))
            quotes[label] = {"raw": res["result"], "amountOut_or_in": str(d[0]), "sqrtPriceX96After": str(d[1]), "ticksCrossed": d[2], "gasEstimate": str(d[3])}
    json.dump(quotes, open(os.path.join(BASE, "quoter_quotes.json"), "w"), indent=1)

    # gas
    gp = rpc("eth_gasPrice", [])["result"]
    gas = {
        "block": PIN,
        "baseFeePerGas": int(bh["baseFeePerGas"], 16),
        "eth_gasPrice": int(gp, 16),
        "gasLimit": int(bh["gasLimit"], 16),
        "saved_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }
    json.dump(gas, open(os.path.join(BASE, "gas_at_pin.json"), "w"), indent=1)

    decoded = {k: v.get("decoded", v.get("error")) for k, v in st.items()}
    json.dump({"block": PIN, "decoded": decoded}, open(os.path.join(BASE, "live_state_decoded.json"), "w"), indent=1)
    json.dump({"block": PIN, "calls": calls_log}, open(os.path.join(BASE, "live_state_raw.json"), "w"), indent=1)

    # DefiLlama prices
    url = "https://coins.llama.fi/prices/current/coingecko:gnosis,coingecko:ethereum,coingecko:solana,coingecko:usd-coin"
    prices = json.load(urllib.request.urlopen(url, timeout=30))
    prices["fetched_at"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    json.dump(prices, open(os.path.join(BASE, "prices.json"), "w"), indent=1)

    # KyberSwap raw aggregator quotes (observed live; saved raw response; no key in URL)
    kyber = {}
    for label, amt in [("sell_100_gno", int(100 * 10**18)), ("sell_500_gno", int(500 * 10**18)), ("sell_1950506_gno", int(1950506.587842101352945312 * 10**18))]:
        params = {"tokenIn": ADDRS["GNO"], "tokenOut": "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE", "amountIn": str(amt), "to": "0xD838F9c9792BF8398e1F5FbFbD3b43c5A86445aa", "gasInclude": "true"}
        try:
            req = urllib.request.Request("https://aggregator-api.kyberswap.com/ethereum/api/v1/routes?" + urllib.parse.urlencode(params), headers={"User-Agent": "Mozilla/5.0", "Accept": "application/json", "x-client-id": "ex272"})
            d = json.load(urllib.request.urlopen(req, timeout=45))
            kyber[label] = d
        except Exception as e:
            kyber[label] = {"error": str(e)}
        time.sleep(1)
    json.dump(kyber, open(os.path.join(BASE, "kyberswap_quotes.json"), "w"), indent=1)

    print("COLLECTED", PIN, bh["hash"], block_out["pin"]["timestamp_iso"])
    print("calcMaxWithdraw", decoded.get("disbursement_calcMaxWithdraw()"))
    print("disb GNO", decoded.get("gno_balance_disb"))
    print("modules", decoded.get("safe_modules_page_from_1"))
    print("quotes", quotes)
    print("kyber", {k: (v.get("data", {}).get("routeSummary", {}).get("amountOut") if isinstance(v, dict) else v) for k, v in kyber.items()})

if __name__ == "__main__":
    main()
