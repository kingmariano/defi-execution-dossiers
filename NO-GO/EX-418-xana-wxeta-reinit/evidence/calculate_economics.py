#!/usr/bin/env python3
"""Deterministic economics calculation for EX-418 from pinned live reads and fresh fork."""
import json, os
OUT=os.path.dirname(os.path.abspath(__file__))
state=json.load(open(os.path.join(OUT,"raw_eth_state_pin.json")))
prices=state["prices"]["coins"]
eth_price=prices["ethereum:0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2"]["price"]
usdt_price=prices["ethereum:0xdac17f958d2ee523a2206206994597c13d831ec7"]["price"]
usdt_exit=json.load(open(os.path.join(OUT,"usdt_exit_probe.json")))
def _num(x): return x.split(" ")[0] if isinstance(x,str) else str(x)

pair_usdt_raw=35432
usdt_out_raw=35430  # fresh fork result: swap(35430,0) leaves 2 raw USDT in pair
gross_usd=(usdt_out_raw/1e6)*usdt_price
# gas measured by fresh forge script dry-run at pin: estimated total gas used for script 340462
attack_gas=340_462
gas_price=state["gas_price_wei"]
attack_gas_eth=attack_gas*gas_price
attack_gas_usd=attack_gas_eth/1e18*eth_price
# USDT -> ETH exit via Uniswap V3 WETH/USDT 500 pool (deep: 7.92M USDT / 4,276.9 WETH at pin)
exit_gas=150_000  # conservative swap + unwrap gas estimate
exit_gas_eth=exit_gas*gas_price
exit_gas_usd=exit_gas_eth/1e18*eth_price
swap_fee_usd=gross_usd*0.0005  # 5 bps pool fee
total_cost_usd=attack_gas_usd+exit_gas_usd+swap_fee_usd
net_usd=gross_usd-total_cost_usd

# sensitivity at dossier pin gas price 197,555,527 wei
old_gas_price=197_555_527
attack_gas_usd_oldpin=attack_gas*old_gas_price/1e18*eth_price
exit_gas_usd_oldpin=exit_gas*old_gas_price/1e18*eth_price
net_usd_oldpin=gross_usd-attack_gas_usd_oldpin-exit_gas_usd_oldpin-swap_fee_usd

out={
 "pinned_block":state["pinned_block"],
 "prices":{"eth_usd":eth_price,"usdt_usd":usdt_price,"wmtx_unvalued":True},
 "gross":{
   "pair_usdt_reserve_raw":pair_usdt_raw,
   "max_usdt_out_raw":usdt_out_raw,
   "gross_usd":gross_usd,
   "pair_usdt_remaining_raw":2,
   "notes":"Hard cap is the pair's entire 0.035432 USDT reserve; V2 invariant leaves 2 raw (0.000002 USDT). No other DEX pool/marketplace exists (exit_venues_onchain.json, DexScreener pairs=null, GeckoTerminal returns only this pair)."
 },
 "costs_fresh":{
   "attack_gas":attack_gas,
   "gas_price_wei":gas_price,
   "attack_gas_eth":attack_gas_eth,
   "attack_gas_usd":attack_gas_usd,
   "exit_gas_estimate":exit_gas,
   "exit_gas_eth":exit_gas_eth,
   "exit_gas_usd":exit_gas_usd,
   "swap_fee_usd":swap_fee_usd,
   "total_cost_usd":total_cost_usd,
   "net_usd":net_usd
 },
 "sensitivity_dossier_pin_gas":{
   "gas_price_wei":old_gas_price,
   "attack_gas_usd":attack_gas_usd_oldpin,
   "exit_gas_usd":exit_gas_usd_oldpin,
   "net_usd":net_usd_oldpin,
   "note":"Still negative even at the dossier pin's much lower 0.1976 gwei gas price."
 },
 "usdt_exit_venue":{
   "route":"WETH/USDT Uniswap V3 0.05% pool 0x11b815efB8f581194ae79006d24E0d814B7697F6 -> WETH -> unwrap ETH",
   "pool_token0":usdt_exit["token0"],"pool_token1":usdt_exit["token1"],"fee":usdt_exit["fee"],
   "usdt_balance_raw":_num(usdt_exit["usdt_balance"]),"weth_balance_raw":_num(usdt_exit["weth_balance"]),
   "slippage_bps_for_0.035_usdt":"<0.01 bps (negligible vs 7.9M USDT / 4,276.9 WETH depth)"
 },
 "conclusion":"Gross hard cap $0.0354 vs attack+exit gas $0.52 at fresh pin; net -$0.487. Even at zero gas, gross < $5 GO floor."
}
with open(os.path.join(OUT,"economics.json"),"w") as f: json.dump(out,f,indent=1)
print(json.dumps(out,indent=1))
