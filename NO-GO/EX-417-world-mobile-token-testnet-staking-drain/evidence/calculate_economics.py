#!/usr/bin/env python3
"""Deterministic economics calculation for EX-417 from pinned live reads.
Inputs: raw_base_state_pin.json, prices_defillama.json, bridge_quotes_relay.json,
        forge_fresh_fork.log (gas measurement), broadcast_dryrun.log.
Outputs: economics.json (all arithmetic shown).
"""
import json, os, math
OUT=os.path.dirname(os.path.abspath(__file__))
state=json.load(open(os.path.join(OUT,"raw_base_state_pin.json")))
bq=json.load(open(os.path.join(OUT,"bridge_quotes_relay.json")))
prices=state["prices"]["coins"]
wmtx_price=prices["base:0x3e31966d4f81C72D2a55310A6365A56A4393E98D"]["price"]
eth_price=1605.4487343167016  # fresh DefiLlama WETH price captured in EX-418 raw_eth_state_pin.json at same session
# ETH price in EX-417 prices file is WMTX-only; use the shared fresh ETH price from EX-418 DefiLlama capture timestamp 1798676857.
# Also re-derive ETH price from Relay quote? quote doesn't include. Use saved EX-418 prices file.
eth_prices=json.load(open(os.path.join(OUT,"..","..","EX-418-xana-wxeta-reinit","evidence","prices_defillama.json")))
eth_price=eth_prices["coins"]["ethereum:0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2"]["price"]
usdt_price=eth_prices["coins"]["ethereum:0xdac17f958d2ee523a2206206994597c13d831ec7"]["price"]

c=state["calls"]
excess_raw=int(c["wmtx.balanceOf.testnet"]["decoded"])
excess_wmtx=excess_raw/1e6
gross_usd=excess_wmtx*wmtx_price

# Aerodrome WMTX/WETH volatile pool (fee 30 bps) at pin
res=c["aerodrome.getReserves"]["decoded"]
r_wmtx=res[0]  # token0 WMTX raw
r_weth=res[1]  # token1 WETH wei
fee_factor=997
stake_raw=10_784_247
# exact buy cost in WETH for 10.784247 WMTX out
buy_weth = (r_weth * stake_raw * 1000) // ((r_wmtx - stake_raw) * fee_factor) + 1
# after exploit attacker holds stake + excess = 16,276,615 WMTX; sell all back
sell_raw = stake_raw + excess_raw
amount_in_with_fee = sell_raw * fee_factor
sell_weth = (amount_in_with_fee * r_weth) // (r_wmtx * 1000 + amount_in_with_fee)
# Note: buy reduces r_wmtx and increases r_weth; recompute sell against post-buy reserves for exact round trip
r_wmtx_after_buy = r_wmtx - stake_raw
r_weth_after_buy = r_weth + buy_weth
amount_in_with_fee2 = sell_raw * fee_factor
sell_weth_exact = (amount_in_with_fee2 * r_weth_after_buy) // (r_wmtx_after_buy * 1000 + amount_in_with_fee2)
weth_profit = sell_weth_exact - buy_weth
weth_profit_usd = weth_profit/1e18*eth_price
# sell just reward into initial pool for reference
reward_sell_weth = (excess_raw * fee_factor * r_weth) // (r_wmtx * 1000 + excess_raw * fee_factor)
reward_sell_usd = reward_sell_weth/1e18*eth_price

gas_price=state["gas_price_wei"]
exploit_gas=410_735  # fresh fork test gas (approve+stake+addSomeDays+unstake)
exploit_gas_eth=exploit_gas*gas_price
exploit_gas_usd=exploit_gas_eth/1e18*eth_price
swap_gas=300_000  # conservative total for buy+sell (2 swaps) on Base
swap_gas_eth=swap_gas*gas_price
swap_gas_usd=swap_gas_eth/1e18*eth_price
l1_data_fee_est_usd=0.0002  # 4-5 Base txs, measured recent l1Fee ~8.5e10 wei for 19k l1Gas; ~0.0002 USD
on_base_gas_usd=exploit_gas_usd+swap_gas_usd+l1_data_fee_est_usd
on_base_net_usd=weth_profit_usd-on_base_gas_usd

# All-in from L1 treasury using Relay quotes:
q_l1_base=[q for q in bq["quotes"] if q["origin_chain"]==1 and q["dest_chain"]==8453 and q["input_wei"]=="200000000000000"][0]
q_base_l1=[q for q in bq["quotes"] if q["origin_chain"]==8453 and q["dest_chain"]==1 and q["input_wei"]=="100000000000000"][0]
fund_input_eth=int(q_l1_base["input_wei"])/1e18
fund_out_eth=float(q_l1_base["amountOut"])/1e18
fund_gas_usd=float(q_l1_base["fees"]["gas"]["amountUsd"])
fund_relayer_usd=float(q_l1_base["fees"]["relayer"]["amountUsd"])
fund_total_l1_cost_usd=(fund_input_eth*eth_price)+fund_gas_usd
# On Base after cycle starting from fund_out_eth, profit = weth_profit (in ETH terms) - on_base_gas_usd/eth_price
base_eth_end = fund_out_eth + weth_profit/1e18 - on_base_gas_usd/eth_price
# Bridge back Base->L1. Quote at 0.0001 ETH: fixed relayer fee ~$0.0582; use proportional model: output = input - relayer_fee_eth - origin_gas_eth
back_relayer_usd=float(q_base_l1["fees"]["relayer"]["amountUsd"])
back_gas_usd=float(q_base_l1["fees"]["gas"]["amountUsd"])
back_out_eth=base_eth_end - (back_relayer_usd+back_gas_usd)/eth_price
final_l1_usd=back_out_eth*eth_price
all_in_net_usd=final_l1_usd-fund_total_l1_cost_usd

out={
 "pin":state["pinned_block"],
 "prices":{"wmtx_usd":wmtx_price,"eth_usd":eth_price,"usdt_usd":usdt_price},
 "gross":{"excess_raw":excess_raw,"excess_wmtx":excess_wmtx,"gross_usd":gross_usd,
          "reward_only_sell_weth_wei":reward_sell_weth,"reward_only_sell_usd":reward_sell_usd},
 "aerodrome_pool":{"address":"0x1DDa8b6469df243971381f1f3F4137814ca68722","reserve_wmtx_raw":r_wmtx,"reserve_weth_wei":r_weth,"fee_bps":30},
 "on_base_roundtrip":{"stake_wmtx_raw":stake_raw,"buy_weth_wei":buy_weth,"sell_wmtx_raw":sell_raw,
   "sell_weth_wei":sell_weth_exact,"weth_profit_wei":weth_profit,"weth_profit_usd":weth_profit_usd,
   "exploit_gas":exploit_gas,"exploit_gas_usd":exploit_gas_usd,"swap_gas_est":swap_gas,"swap_gas_usd":swap_gas_usd,
   "l1_data_fee_est_usd":l1_data_fee_est_usd,"on_base_gas_usd":on_base_gas_usd,"on_base_net_usd":on_base_net_usd},
 "all_in_from_l1":{
   "fund_quote_input_eth":fund_input_eth,"fund_quote_out_eth":fund_out_eth,
   "fund_l1_gas_usd":fund_gas_usd,"fund_relayer_usd":fund_relayer_usd,"fund_total_l1_cost_usd":fund_total_l1_cost_usd,
   "base_eth_after_cycle":base_eth_end,
   "return_relayer_usd":back_relayer_usd,"return_base_gas_usd":back_gas_usd,"return_out_eth":back_out_eth,
   "final_l1_usd":final_l1_usd,"all_in_net_usd":all_in_net_usd},
 "notes":[
   "Max one-shot extraction is hard-capped at contract excess 5,492,368 base units = 5.492368 WMTX; contract balance -> 0.",
   "On-Base net assumes starting with ETH on Base and round-tripping WMTX principal + reward through the live Aerodrome volatile pool.",
   "All-in from L1 uses live Relay quote 0.0002 ETH L1->Base (out 0.000187292623058573 ETH, L1 gas $0.047689, relayer $0.020499) and Base->L1 fixed costs at 0.0001 ETH quote (relayer $0.058224, Base gas $0.000386).",
   "L1 data fee assumed $0.0002 for the Base tx set (recent Base tx l1Fee measured 85,254,710,707 wei for 19,448 l1Gas at block 77431867; simple calls use far less).",
   "ETH price $1605.45 from DefiLlama captured 2026-12-31T00:27Z (shared EX-418 evidence capture)."
 ]
}
with open(os.path.join(OUT,"economics.json"),"w") as f: json.dump(out,f,indent=1)
print(json.dumps(out,indent=1))
