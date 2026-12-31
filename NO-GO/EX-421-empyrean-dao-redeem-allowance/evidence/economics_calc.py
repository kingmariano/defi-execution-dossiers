#!/usr/bin/env python3
import json, os, requests
OUT = os.path.dirname(os.path.abspath(__file__))

def load(n): return json.load(open(os.path.join(OUT,n)))

px = load("prices_fresh.json")["response_json"]["coins"]
eth_px = px["coingecko:ethereum"]["price"]
usdc_px = px["coingecko:usd-coin"]["price"]
gas = load("gas_fresh.json")
gas_price_wei = int(gas["eth_gasPrice"]["result"],16)
m = load("swap_math_fresh.json")
gas_used_4tx = 373834  # fresh fork test: 289,834 internal + 4*21,000 intrinsic
gross_raw = m["max_payout_capped_by_deployer"] - 4  # 69,978 received - 4 raw USDC spent
gross_usd = (gross_raw / 1e6) * usdc_px
gas_eth = gas_used_4tx * gas_price_wei / 1e18
gas_usd = gas_eth * eth_px
net_on_aurora = gross_usd - gas_usd
be_gas_price_wei = ((gross_usd / eth_px) / gas_used_4tx) * 1e18
be_eth_price = gross_usd / gas_eth

# live Ethereum L1 gas for bridge cost sizing
r = requests.post("https://ethereum-rpc.publicnode.com", json={"jsonrpc":"2.0","id":1,"method":"eth_gasPrice","params":[]}, timeout=30)
l1 = r.json()
open(os.path.join(OUT,"l1_gas_fresh.json"),"w").write(json.dumps({"url":"https://ethereum-rpc.publicnode.com","method":"eth_gasPrice","response":l1}, indent=1))
l1_gas_wei = int(l1["result"],16)
bridge_rows = {}
for gas_units in (21000, 100000, 150000, 200000):
    eth_cost = gas_units * l1_gas_wei / 1e18
    bridge_rows[str(gas_units)] = {"gas_units":gas_units,"eth":eth_cost,"usd":eth_cost*eth_px}
# illustrative two L1 interactions (deposit + withdrawal finalize), 150k gas each
allin_net_gt0 = gross_usd - gas_usd - bridge_rows["150000"]["usd"] - bridge_rows["150000"]["usd"]
calc = {
 "pin_block": m["pin_block"],
 "prices": {"eth_usd":eth_px,"usdc_usd":usdc_px,"source":"coins.llama.fi timestamp "+str(px["coingecko:ethereum"]["timestamp"])},
 "aurora_gas_price_wei": gas_price_wei,
 "gross": {
   "max_payout_raw_usdc": m["max_payout_capped_by_deployer"],
   "spent_to_buy_empyr_raw_usdc": 4,
   "net_raw_usdc": gross_raw,
   "net_usdc": gross_raw/1e6,
   "net_usd": gross_usd,
   "max_empyr_bought_raw": m["max_empr_for_deployer_balance"],
   "formula": "49,979,921 raw EMPYR -> floor(49,979,921*1,400,142,262,470,753,400/1e21)=69,978 raw USDC; minus 4 raw USDC swap input = 69,974 raw USDC ($0.069960 net)"
 },
 "gas": {
   "poc_internal_gas_used": 289834,
   "intrinsic_4_eoa_txs": 84000,
   "total_gas_4tx": gas_used_4tx,
   "gas_eth": gas_eth,
   "gas_usd": gas_usd
 },
 "net_on_aurora_usd": net_on_aurora,
 "breakeven": {
   "gas_price_gwei": be_gas_price_wei/1e9,
   "eth_usd_at_70M_wei": be_eth_price
 },
 "l1_gas_price_wei": l1_gas_wei,
 "l1_bridge_cost_sizing": bridge_rows,
 "all_in_illustrative_eth_treasury_net_usd": allin_net_gt0,
 "all_in_note": "Rainbow Bridge charges 0 protocol fee (live Aurora docs) but requires an Ethereum L1 deposit tx and an Ethereum L1 finalize tx for withdrawal; even 150k gas each at live L1 gas price exceeds the entire ~$0.07 gross (deposit+finalize = $"+f"{2*bridge_rows['150000']['usd']:.4f}"+"). Even a single 21k L1 tx ($"+f"{bridge_rows['21000']['usd']:.4f}"+") plus Aurora gas $"+f"{gas_usd:.4f}"+" makes all-in <= $"+f"{gross_usd-gas_usd-bridge_rows['21000']['usd']:.4f}"+".",
 "max_realizable_to_eth_treasury": 0.0,
 "capital_lockup_usd": 4/1e6*usdc_px
}
open(os.path.join(OUT,"economics_calc.json"),"w").write(json.dumps(calc, indent=1))
print(json.dumps(calc, indent=1))
