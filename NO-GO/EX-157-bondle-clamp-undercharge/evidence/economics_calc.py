#!/usr/bin/env python3
import json, os
D = os.path.dirname(os.path.abspath(__file__))
load = lambda f: json.load(open(os.path.join(D, f)))
fr = load('fork_result.json')
lm = load('live_math.json')
prices = load('llama_prices_raw.json')['coins']
bone_p = prices['coingecko:bone-shibaswap']['price']
shib_p = prices['coingecko:shiba-inu']['price']
eth_p = prices['coingecko:ethereum']['price']
# gross BONE before gas from fork receipts + fork gas cost (gas independent)
gross_bone = fr['sum_11_positive_net_delta_BONE'] + fr['sum_11_positive_gas_BONE_fork']
gas_used = fr['sum_11_positive_gas_used']
live_gas_price = 1500000015  # wei, live eth_gasPrice at pin
live_gas_wei = gas_used * live_gas_price
live_gas_bone = live_gas_wei / 1e18
net_bone = gross_bone - live_gas_bone
# exit BONE->WBONE->SHIB through Shibaswap V1 pair 0xe181...
R_SHIB = 343923675133282109046240698
R_WBONE = 32286326739892461124447
amt_in = int(net_bone * 1e18)
amt_eff = amt_in * 997 // 1000
shib_out = R_SHIB * amt_eff // (R_WBONE + amt_eff)
shib_human = shib_out / 1e18
exit_gross_usd = shib_human * shib_p
# Ethereum exit/sell gas est: PoS exit (~250k) + approve+swap on ShibaSwap/Uni (~200k) at 101.9m wei, ETH 1546
eth_exit_gas_usd = (450000 * 101899452 * 1e-18) * eth_p
exit_net_usd = exit_gross_usd - eth_exit_gas_usd
capital_path_usd = 2525 * bone_p
# flash swap single-token BMFv2 example: borrow maxV 2466.252525 BONE, fee 0.3% 7.3988 BONE
maxV_bmfv2 = (2500 - 58.41) / 0.99
flash_fee_bmfv2 = maxV_bmfv2 * 0.003
out = {
  'prices': {'bone': bone_p, 'shib': shib_p, 'eth': eth_p},
  'gross_bone_before_gas': gross_bone,
  'live_gas_price_wei': live_gas_price,
  'gas_used': gas_used,
  'live_gas_bone': live_gas_bone,
  'net_bone_after_gas': net_bone,
  'net_bone_usd_at_bone_price': net_bone * bone_p,
  'exit_via_wbone_shib': {
    'pair': '0xe1812d1484fC58E7C0d8380D1cC4EeB336670B66',
    'reserve_shib_raw': str(R_SHIB), 'reserve_wbone_raw': str(R_WBONE),
    'shib_out_raw': str(shib_out), 'shib_out_human': shib_human,
    'shib_usd': exit_gross_usd,
    'eth_exit_gas_usd_est': eth_exit_gas_usd,
    'net_realizable_usd': exit_net_usd
  },
  'capital_path': {
    'required_bone_upfront': 2525,
    'bone_cost_usd': capital_path_usd,
    'note': 'buy BONE on Ethereum + bridge to Shibarium (or WBONE/USDC on Shibarium at ~$0.229 costs ~$578 > $500 budget); 2525 BONE at market ~$85.6 fits $500'
  },
  'flashswap_slice': {
    'single_bmfv2_maxV_bone': maxV_bmfv2,
    'flash_fee_bone': flash_fee_bmfv2,
    'bmfv2_gross_profit_bone': 29.17604,
    'net_bone_before_exit': 29.17604 - flash_fee_bmfv2,
    'net_usd_after_exit_est': (29.17604 - flash_fee_bmfv2) * bone_p - eth_exit_gas_usd
  },
  'verdict_numbers': {
    'expected_profit_now_usd': round(exit_net_usd, 2),
    'max_profit_usd': round(max(net_bone * bone_p - eth_exit_gas_usd, exit_net_usd), 2),
    'min_capital_usd': round(capital_path_usd + 1.2, 2),
    'min_capital_flash_slice_usd': 0.12
  }
}
json.dump(out, open(os.path.join(D, 'economics.json'), 'w'), indent=1)
print(json.dumps(out, indent=1))
