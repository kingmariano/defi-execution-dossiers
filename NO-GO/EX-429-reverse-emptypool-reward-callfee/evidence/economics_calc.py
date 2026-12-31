#!/usr/bin/env python3
"""EX-429 Reverse historic value and live halt economics (read-only arithmetic)."""
import json, os, datetime
HERE=os.path.dirname(os.path.abspath(__file__))
live=json.load(open(os.path.join(HERE,"live_state_harmony_decoded.json")))
def v(x): return x["value"] if isinstance(x,dict) and "value" in x else x

# fork-proven outputs at final block 93,624,315 (from ReversePoC fork test and broadcast dry-run)
wone_gain_raw=98035813655829633956
ust_gain_raw=1382778291998577443
t2_callfee_raw=365849697985337133541459
gas_used=645790  # original PoC reported gas (our fork measured 647,810 test / 639,944 exploit slice)
gas_used_fork_test=647810
gas_price_wei=v(live["gas_price_wei"])
gas_cost_one_wei=gas_used*gas_price_wei  # in wei ONE (18 decimals)

# live pair reserves
p1=live["pairs"]["Pair_T2_WONE"]["getReserves"]["value"]
p2=live["pairs"]["Pair_UST_T2"]["getReserves"]["value"]
p_ust_wone=live["pairs"]["Pair_UST_WONE_official"]["getReserves"]["value"]
p_wone_1usdc=live["pairs"]["Pair_WONE_1USDC"]["getReserves"]["value"]

def jewel_out(amount_in, r_in, r_out):
    # original PoC used 0.30% fee formula (997/1000); pair is JewelPair fork
    a=amount_in*997
    return (a*r_out)//(r_in*1000+a) - 1

# UST -> WONE via official UST/WONE pair 0x6135 (token0 UST, token1 WONE) using exact PoC 0.3% formula
ust_to_wone = jewel_out(ust_gain_raw, p_ust_wone[0], p_ust_wone[1])
# check quote at nominal 0.9742 ratio used by dossier
ust_to_wone_simple = ust_gain_raw * p_ust_wone[1] // p_ust_wone[0]

# live historical prices at final block timestamp 1789051303
wone_price_defillama=0.0006472708969276761
wone_price_coingecko_close=0.0006455836325023916

def usd(raw, price): return raw/1e18*price

wone_usd_ll=usd(wone_gain_raw,wone_price_defillama)
ust_as_wone_usd_ll=usd(ust_to_wone,wone_price_defillama)
gross_ll=wone_usd_ll+ust_as_wone_usd_ll
gas_usd_ll=(gas_cost_one_wei/1e18)*wone_price_defillama
net_ll=gross_ll-gas_usd_ll

# dossier valuation: assumed 1USDC=$1 from WONE/1USDC pair -> WONE = 462498.866032/2574788.635763 = 0.179625...
implied_wone_from_1usdc = (p_wone_1usdc[0]/1e6)/(p_wone_1usdc[1]/1e18)
implied_1usdc_usd = wone_price_defillama/implied_wone_from_1usdc
dossier_wone_usd=usd(wone_gain_raw,implied_wone_from_1usdc)
dossier_ust_usd=usd(ust_to_wone_simple,implied_wone_from_1usdc)
dossier_total=dossier_wone_usd+dossier_ust_usd
dossier_net=dossier_total-(gas_cost_one_wei/1e18)*implied_wone_from_1usdc

out={
 "final_block":live["latest_block"]["number"],
 "final_block_hash":live["latest_block"]["hash"],
 "final_block_timestamp":live["latest_block"]["timestamp"],
 "final_block_iso":live["latest_block"]["timestamp_iso"],
 "gas_price_wei":gas_price_wei,
 "fork_outputs":{"t2_callfee_raw":str(t2_callfee_raw),"wone_gain_raw":str(wone_gain_raw),"ust_gain_raw":str(ust_gain_raw)},
 "gas":{"poC_gas":gas_used,"fork_test_gas":gas_used_fork_test,"gas_cost_one_wei":str(gas_cost_one_wei),"gas_cost_one":gas_cost_one_wei/1e18,"gas_cost_usd_ll":gas_usd_ll},
 "pair_reserves":{"pair_T2_WONE":p1,"pair_UST_T2":p2,"pair_UST_WONE_official":p_ust_wone,"pair_WONE_1USDC":p_wone_1usdc},
 "ust_to_wone":{"via_official_ust_wone_pair_raw":str(ust_to_wone),"via_simple_ratio_raw":str(ust_to_wone_simple),"simple_ratio_wone_per_ust":p_ust_wone[1]/p_ust_wone[0]},
 "prices":{"wone_usd_defillama_at_pin_ts":wone_price_defillama,"wone_usd_coingecko_close_2026_09_10":wone_price_coingecko_close,
           "implied_wone_usd_if_1usdc_par":implied_wone_from_1usdc,"implied_1usdc_usd_at_true_wone_price":implied_1usdc_usd},
 "true_value_at_halt":{
   "wone_gain_usd":wone_usd_ll,
   "ust_gain_as_wone_usd":ust_as_wone_usd_ll,
   "gross_usd":gross_ll,
   "gas_usd":gas_usd_ll,
   "net_usd":net_ll
 },
 "dossier_valuation_error":{
   "dossier_wone_usd":dossier_wone_usd,
   "dossier_ust_usd":dossier_ust_usd,
   "dossier_gross_usd":dossier_total,
   "dossier_net_usd":dossier_net,
   "overstatement_factor":dossier_net/net_ll if net_ll>0 else None,
   "reason":"Dossier valued 1USDC at $1 using WONE/1USDC pair, but Harmony bridged 1USDC is depegged: WONE market price at final block = $0.0006473 (DefiLlama/CoinGecko); WONE/1USDC reserve ratio 0.1796 1USDC/WONE implies 1 1USDC = $0.00360, not $1."
 },
 "live_now":{"chain_halted":True,"realizable_usd_now":0.0,"reason":"Harmony L1 permanently ceased block production at 93624315 (2026-09-10T14:41:43Z); no tx can be mined; ONE migrated to ERC-20 on Ethereum; contract-held WONE/T2 liquidity cannot be migrated/exited."}
}
json.dump(out,open(os.path.join(HERE,"economics_calc.json"),"w"),indent=1)
print(json.dumps(out["true_value_at_halt"],indent=1))
print(json.dumps(out["dossier_valuation_error"],indent=1))
print("implied WONE from 1USDC",implied_wone_from_1usdc,"implied 1USDC USD",implied_1usdc_usd)
print("ust_to_wone",ust_to_wone/1e18,"simple",ust_to_wone_simple/1e18)
