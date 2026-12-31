#!/usr/bin/env python3
import json, os
OUT=os.path.dirname(os.path.abspath(__file__))
def load(n): return json.load(open(os.path.join(OUT,n)))
px=load("prices_fresh.json")["response_json"]["coins"]
eth_px=px["coingecko:ethereum"]["price"]
avax_px=px["coingecko:avalanche-2"]["price"]
usdc_px=px["coingecko:usd-coin"]["price"]
gas=load("gas_fresh.json")
gas_price_wei=int(gas["eth_gasPrice"]["result"],16)
gas_total=615831
gross_raw=101194
gross_usd=gross_raw/1e6*usdc_px
gas_avax=gas_total*gas_price_wei/1e18
gas_usd=gas_avax*avax_px
swap_wei=1040093555581
swap_avax=swap_wei/1e18
swap_usd=swap_avax*avax_px
net_avax_usd=gross_usd-gas_usd-swap_usd
be_gas_wei=((gross_usd-swap_usd)/(gas_total*avax_px))*1e18
be_avax_usd=(gross_usd-swap_usd)/gas_avax
# bridge quotes saved (LI.FI live at 2026-12-31T00:23Z; later 00:35 fetch rate-limited)
q_small=json.load(open(os.path.join(OUT,"lifi_quote_0.0001eth_to_avax.json")))
q_big=json.load(open(os.path.join(OUT,"lifi_quote_0.001eth_to_avax.json")))
def qsum(q):
 e=q["estimate"]
 fees=sum(float(x.get("amountUSD") or 0) for x in e.get("feeCosts",[]))
 gasc=sum(float(x.get("amountUSD") or 0) for x in e.get("gasCosts",[]))
 return {"tool":q.get("tool"),"fromAmount_wei":e.get("fromAmount"),"toAmount_wei":e.get("toAmount"),"toAmountMin_wei":e.get("toAmountMin"),"executionDuration_s":e.get("executionDuration"),"fees_usd":fees,"l1_gas_usd":gasc,"toAmount_avax":int(e.get("toAmount"))/1e18,"toAmount_usd_at_fresh_avax":int(e.get("toAmount"))/1e18*avax_px}
calc={
 "pin_block":104491104,
 "prices":{"eth_usd":eth_px,"avax_usd":avax_px,"usdc_usd":usdc_px,"source":"coins.llama.fi timestamp "+str(px["coingecko:avalanche-2"]["timestamp"])},
 "avalanche_gas_price_wei":gas_price_wei,
 "basefee_wei":20000000000,
 "gross":{"max_claim_raw_usdce":gross_raw,"max_claim_usdce":gross_raw/1e6,"usd":gross_usd,"min_burn_fusd_raw":101295295295295296,"min_swap_avax_wei":swap_wei},
 "gas":{"fresh_fork_gas_total_5_txs":gas_total,"gas_avax":gas_avax,"gas_usd":gas_usd,"note":"615,831 includes 5x21,000 intrinsic (swap 233,632 + approve 68,407 + mint 107,908 + burnToRedeem 118,426 + claim 87,458)"},
 "swap_cost":{"avax":swap_avax,"usd":swap_usd,"leftover_fusd_raw":58041},
 "net_on_avalanche_usd":net_avax_usd,
 "min_capital_on_avalanche_usd":gas_usd+swap_usd,
 "breakeven":{"gas_price_gwei":be_gas_wei/1e9,"avax_usd_at_20gwei":be_avax_usd},
 "maturity":{"claim_delay_seconds":2592000,"if_burn_at_pin_timestamp_utc":"2026-12-31T00:20:30Z","earliest_claim_utc":"2027-01-30T00:20:30Z","fresh_fork_timestamp_after_claim":1801268432},
 "bridge_funding_quotes_saved":{
   "0.0001_eth_to_avax":qsum(q_small),
   "0.001_eth_to_avax":qsum(q_big),
   "note":"Both routes have fixed bridge fees + L1 gas ~$0.20 or more, exceeding the entire $0.10117 gross and >2x the $0.0307 Avalanche net; 0.0001 ETH quote yields only 0.01196655 AVAX (< required ~0.01232 AVAX gas+swap) while total fees+L1 gas ~$0.208 + input $0.162."
 },
 "all_in_from_eth_treasury_usd":"negative: fixed funding costs (~$0.20+) > gross $0.10117; exit/repatriation of $0.101 also below any observed bridge/CEX minimum",
 "max_realizable_to_eth_treasury":0.0
}
open(os.path.join(OUT,"economics_calc.json"),"w").write(json.dumps(calc,indent=1))
print(json.dumps(calc,indent=1))
