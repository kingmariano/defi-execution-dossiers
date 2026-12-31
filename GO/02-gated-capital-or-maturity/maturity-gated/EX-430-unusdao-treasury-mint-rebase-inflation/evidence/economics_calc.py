#!/usr/bin/env python3
"""EX-430 UnusDao live-state economic model: flash-stake exploit, pool exit optimization,
backlog accumulation curve, fork-measured gas, live bridge quotes, time-to-$5. Read-only arithmetic."""
import json, math, os
from datetime import datetime, timezone

HERE = os.path.dirname(os.path.abspath(__file__))
d = json.load(open(os.path.join(HERE, "live_state_decoded.json")))
def val(x): return x["value"] if isinstance(x, dict) and "value" in x else x

UDO = 10**9
BUSD = 10**18
pin_block = d["latest_block"]["number"]
pin_ts = d["latest_block"]["timestamp"]
pin_iso = d["latest_block"]["timestamp_iso"]
gas_price_wei = d["gas_price_wei"]
gas_limit = d["latest_block"]["gasLimit"]
sec_per_block = d["seconds_per_block_approx"]

supply0 = val(d["tokens"]["UDO_totalSupply"])
s0_circ = val(d["tokens"]["sUDO_circulatingSupply"])
next_eb = val(d["distributor"]["nextEpochBlock"])
epoch_len = val(d["distributor"]["epochLength"])
rate = val(d["distributor"]["info0"])[0]
r1_udo, r1_busd = val(d["pairs"]["Pair1"]["getReserves"])[0], val(d["pairs"]["Pair1"]["getReserves"])[1]
r2_udo, r2_busd = val(d["pairs"]["Pair2"]["getReserves"])[0], val(d["pairs"]["Pair2"]["getReserves"])[1]
wbnb_wbnb, wbnb_busd = val(d["pairs"]["WBNB_BUSD"]["getReserves"])[0], val(d["pairs"]["WBNB_BUSD"]["getReserves"])[1]
bnb_price_busd = (wbnb_busd / 1e18) / (wbnb_wbnb / 1e18)

# flash borrow max from both UDO pairs, exact fees
q1 = r1_udo - 1; q2 = r2_udo - 1; Borrow = q1 + q2
repay1 = (q1 * 1000 + 997) // 998
repay2 = (q2 * 10000 + 9974) // 9975
fee_raw = (repay1 - q1) + (repay2 - q2)
u1_after = r1_udo + (repay1 - q1)
u2_after = r2_udo + (repay2 - q2)
b1, b2 = r1_busd, r2_busd

def sale_out(x1, x2):
    o1 = (b1 * x1 * 998) // (u1_after * 1000 + x1 * 998)
    o2 = (b2 * x2 * 9975) // (u2_after * 10000 + x2 * 9975)
    o1 = o1 - 1 if o1 > 0 else 0
    o2 = o2 - 1 if o2 > 0 else 0
    return o1 + o2, o1, o2

def optimal_sale(L):
    lo, hi = 0, L
    for _ in range(120):
        if hi - lo < 50: break
        m1 = lo + (hi - lo)//3; m2 = hi - (hi - lo)//3
        if sale_out(m1, L-m1)[0] < sale_out(m2, L-m2)[0]: lo = m1
        else: hi = m2
    best = (-1,0,0,0)
    for x in range(max(0, lo-100), min(L, hi+100)+1, max(1,(hi-lo)//200 or 1)):
        v = sale_out(x, L-x)
        if v[0] > best[0]: best=(v[0],x,L-x,v)
    return best

def minted_at(N):
    supply = supply0
    for _ in range(N):
        supply += supply * rate // 1_000_000
    return supply - supply0

def exploit_raw(N):
    minted = minted_at(N)
    reward = minted * Borrow // (s0_circ + Borrow)
    leftover = reward - fee_raw
    if leftover <= 0:
        return {"N": N, "minted_udo": minted/UDO, "reward_udo": reward/UDO,
                "leftover_udo": leftover/UDO, "busd_out_raw": 0, "gross_profit_busd": 0.0,
                "sell_pair1_udo": 0.0, "sell_pair2_udo": 0.0}
    out_raw, x1, x2, _ = optimal_sale(leftover)
    return {"N": N, "minted_udo": minted/UDO, "reward_udo": reward/UDO,
            "leftover_udo": leftover/UDO, "busd_out_raw": out_raw,
            "gross_profit_busd": out_raw / BUSD,
            "sell_pair1_udo": x1/UDO, "sell_pair2_udo": x2/UDO}

# Fork-measured gas: N=155 -> 4,335,406; N=5500 -> 72,073,296 (includes contract deploy + full exploit)
# linear fit + 130,000 intrinsic/calldata buffer for two real txs (deploy tx + exploit tx)
f155, f5500 = 4_773_024, 72_764_466
gas_per_mint = (f5500 - f155) / (5500 - 155)
gas_base = f155 - gas_per_mint * 155
extra_tx_gas_buffer = 130_000
def gas_used(N):
    return gas_base + gas_per_mint * N + extra_tx_gas_buffer
def gas_cost_usd(N):
    return gas_used(N) * gas_price_wei / 1e18 * bnb_price_busd

# Live cross-chain cost stack (LiFi quote files in evidence/bridge_quotes_fresh.json)
# ETH -> BNB via LiFi Relay, 0.001 ETH -> 0.003378079587 BNB for N<=~5000; 0.002 ETH -> 0.006798578955 BNB otherwise.
# Source L1 gas $0.2838; fees: 0.001 ETH quote fromUSD 1.6149 toUSD 1.5791 -> 0.0358; 0.002 quote diff 0.0519.
# Residual BNB sweep back to ETH via Relay: fixed ~$0.082 (from BNB->ETH 0.002 quote diff 0.0723 + source gas 0.0097).
entry_overhead_001 = (1.6149 - 1.5791) + 0.2838 + 0.082   # = 0.4016
entry_overhead_002 = (3.2299 - 3.1780) + 0.2838 + 0.082   # = 0.4177
# BSC extra gas for BUSD approve/swap + USDT approve/Relay bridge ~710k gas
extra_bsc_gas_usd = 710_000 * gas_price_wei / 1e18 * bnb_price_busd
# BUSD -> USDT PancakeSwap pair 0x7efaef... fee 0.25% (reserves ~1.356M/1.356M, price impact negligible)
def exit_cost_usd(gross_busd):
    swap_fee = gross_busd * 0.0025
    # LiFi USDT BSC -> USDT ETH Relay quote: 6 USDT cost 0.1303, 8 -> 0.1371, 10 -> 0.1438; interpolation
    if gross_busd <= 6: bridge = 0.1303
    elif gross_busd <= 8: bridge = 0.1303 + (gross_busd-6)/2*(0.1371-0.1303)
    elif gross_busd <= 10: bridge = 0.1371 + (gross_busd-8)/2*(0.1438-0.1371)
    else: bridge = 0.1438 + (gross_busd-10)*0.0035
    return swap_fee + bridge + extra_bsc_gas_usd

def funding_overhead(N):
    # 0.001 ETH funds 0.003378 BNB; enough through N ~ 5000 (gas 0.0033 BNB incl buffer)
    gas_bnb = (gas_used(N) + 710_000) * gas_price_wei / 1e18
    if gas_bnb <= 0.003378:
        return entry_overhead_001, "0.001 ETH -> 0.003378 BNB (LiFi Relay), residual BNB swept"
    return entry_overhead_002, "0.002 ETH -> 0.006799 BNB (LiFi Relay), residual BNB swept"

def net_at(N):
    e = exploit_raw(N)
    overhead, note = funding_overhead(N)
    ex = exit_cost_usd(e["gross_profit_busd"])
    return e["gross_profit_busd"] - gas_cost_usd(N) - overhead - ex, e, overhead, ex, note

def first_N_for(target=5.0):
    lo, hi = 1, 5000
    while lo < hi:
        mid = (lo+hi)//2
        if net_at(mid)[0] >= target: hi = mid
        else: lo = mid+1
    N = lo
    net, e, oh, ex, note = net_at(N)
    block_first = next_eb + (N-1)*epoch_len
    if block_first < pin_block: block_first = pin_block
    sec = (block_first - pin_block) * sec_per_block
    date = datetime.fromtimestamp(pin_ts + sec, tz=timezone.utc).isoformat()
    return {"N": N, "block_first": block_first, "days_from_pin": sec/86400,
            "date_utc": date, "gross_usd": e["gross_profit_busd"],
            "gas_usd": gas_cost_usd(N), "entry_overhead_usd": oh,
            "exit_cost_usd": ex, "net_usd": net, **e, "funding_note": note}

cur_e = exploit_raw(155)
cur_net_now_onchain = cur_e["gross_profit_busd"] - gas_cost_usd(155)
cur_net_allin = cur_net_now_onchain - entry_overhead_001 - exit_cost_usd(cur_e["gross_profit_busd"])

maturity = first_N_for(5.0)
# max practical N=5500 (fork-tested; attack tx ~70.9m gas < 80m block limit)
maxN = 5500
max_e = exploit_raw(maxN)
max_net, _, max_oh, max_ex, max_note = net_at(maxN)
max_block = next_eb + (maxN-1)*epoch_len
max_days = (max_block - pin_block)*sec_per_block/86400
max_date = datetime.fromtimestamp(pin_ts + (max_block-pin_block)*sec_per_block, tz=timezone.utc).isoformat()

# sensitivity: gas price 0.1 and 0.2 gwei, no residual sweep, etc.
def net_at_gasprice(N, gp_wei):
    e = exploit_raw(N)
    gcost = gas_used(N)*gp_wei/1e18*bnb_price_busd
    ex = exit_cost_usd(e["gross_profit_busd"])
    # funding needs more BNB if gas high; approximate entry overhead 0.001->0.002 switch
    gas_bnb=(gas_used(N)+710_000)*gp_wei/1e18
    oh = entry_overhead_001 if gas_bnb<=0.003378 else entry_overhead_002
    return e["gross_profit_busd"]-gcost-oh-ex

sens = {}
for gp in (50_000_000, 100_000_000, 200_000_000):
    lo,hi=1,5000
    while lo<hi:
        mid=(lo+hi)//2
        if net_at_gasprice(mid,gp)>=5.0: hi=mid
        else: lo=mid+1
    block=next_eb+(lo-1)*epoch_len
    days=(block-pin_block)*sec_per_block/86400
    sens[str(gp)]={"N_first_net5":lo,"days":days,"date_utc":datetime.fromtimestamp(pin_ts+(block-pin_block)*sec_per_block,tz=timezone.utc).isoformat(),"net_at_N":net_at_gasprice(lo,gp)}

curve=[]
for N in (155,250,500,1000,1500,2000,2500,3000,maturity["N"],4000,4500,5000,5500):
    e=exploit_raw(N)
    net,g,oh,ex,note=net_at(N)
    block=next_eb+(N-1)*epoch_len
    if block<pin_block: block=pin_block
    days=(block-pin_block)*sec_per_block/86400
    curve.append({"N":N,"days_from_pin":days,"gross_usd":e["gross_profit_busd"],
                  "gas_used":gas_used(N),"gas_usd":gas_cost_usd(N),
                  "entry_overhead_usd":oh,"exit_cost_usd":ex,"net_usd":net,
                  "block":block,"date_utc":datetime.fromtimestamp(pin_ts+(block-pin_block)*sec_per_block,tz=timezone.utc).isoformat()})

out={
 "pin_block":pin_block,"pin_iso":pin_iso,"gas_price_wei":gas_price_wei,"gas_limit":gas_limit,
 "seconds_per_block":sec_per_block,"bnb_price_busd":bnb_price_busd,
 "supply0_raw":supply0,"sUDO_circulating_raw":s0_circ,"nextEpochBlock":next_eb,"epochLength":epoch_len,"rate":rate,
 "pair1":{"udo_raw":r1_udo,"busd_raw":r1_busd,"swap_fee":"0.2% (Biswap swapFee=2/1000)"},
 "pair2":{"udo_raw":r2_udo,"busd_raw":r2_busd,"swap_fee":"0.25% (Pancake 25/10000)"},
 "borrow_udo_raw":Borrow,"fee_raw":fee_raw,"repay1_raw":repay1,"repay2_raw":repay2,
 "gas_model":{"fork_N155_gas":f155,"fork_N5500_gas":f5500,"base":gas_base,"per_mint":gas_per_mint,"tx_buffer":extra_tx_gas_buffer},
 "current":{"N":155,"gross_busd":cur_e["gross_profit_busd"],"gas_usd":gas_cost_usd(155),
            "onchain_net_usd":cur_net_now_onchain,"entry_overhead_usd":entry_overhead_001,
            "exit_cost_usd":exit_cost_usd(cur_e["gross_profit_busd"]),"allin_net_usd":cur_net_allin},
 "maturity_plan":{"target_usd":5.0, **maturity},
 "max_plan":{"N":maxN,"block":max_block,"days_from_pin":max_days,"date_utc":max_date,
             "gross_usd":max_e["gross_profit_busd"],"gas_usd":gas_cost_usd(maxN),
             "entry_overhead_usd":max_oh,"exit_cost_usd":max_ex,"net_usd":max_net,
             "funding_note":max_note,"fork_leftover_udo_raw":280030452633922,
             "fork_busd_out_raw":9180584159403349148,"fork_gas":72073296},
 "gas_price_sensitivity":sens,
 "curve":curve,
 "exit_cost_parameters":{"busd_usdt_pair":"0x7efaef62fddcca950418312c6c91aef321375a00",
    "busd_usdt_reserves":"1,357,635.886832 USDT / 1,355,784.500165 BUSD",
    "busd_swap_fee":"0.25%", "lifi_usdt_bridge_fees":{"6":0.1303,"8":0.1371,"10":0.1438},
    "entry_overhead_001_eth":entry_overhead_001,"entry_overhead_002_eth":entry_overhead_002,
    "extra_bsc_gas_usd":extra_bsc_gas_usd},
}
json.dump(out, open(os.path.join(HERE,"economics_calc.json"),"w"), indent=1)
print("pin",pin_block,pin_iso,"BNB",bnb_price_busd,"gas/per_mint",gas_base,gas_per_mint)
print("current",out["current"])
print("maturity",json.dumps(out["maturity_plan"],indent=1))
print("max",json.dumps(out["max_plan"],indent=1))
print("sens",json.dumps(sens,indent=1))
print("curve:")
for r in curve: print(r["N"], round(r["days_from_pin"],1), round(r["gross_usd"],4), round(r["net_usd"],4), r["date_utc"])
