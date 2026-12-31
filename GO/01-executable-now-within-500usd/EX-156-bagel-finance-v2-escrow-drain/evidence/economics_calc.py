#!/usr/bin/env python3
import json, os
D = os.path.dirname(os.path.abspath(__file__))
load = lambda f: json.load(open(os.path.join(D, f)))

prices = load('llama_prices_raw.json')['coins']
tok_price = {v['symbol']: (v['price'], v['decimals']) for v in prices.values()}
items = [
    ('TDI STON', 8519551749, 'STON'), ('TDI DUST', 4260690925, 'DUST'), ('TDI STORM', 413370137867, 'STORM'),
    ('TOI DOGS', 565852070966, 'DOGS'), ('TOI REDO', 1273683400, 'REDO'), ('TOI CATS', 591526619719, 'CATS'),
    ('TOI NOT', 37780778031, 'NOT'), ('TOI PX', 804395024, 'PX'),
    ('ESC001 DUST', 1495987495, 'DUST'), ('ESC002 STON', 1291191642, 'STON'), ('ESC002 DUST', 859162717, 'DUST')]
oracle_total = 0.0
item_rows = []
for name, raw, sym in items:
    p, dec = tok_price[sym]
    usd = raw / (10 ** dec) * p
    oracle_total += usd
    item_rows.append({'item': name, 'raw': str(raw), 'symbol': sym, 'decimals': dec, 'human': raw / (10 ** dec), 'price_usd': p, 'usd': usd})

ston_q = load('stonfi_combined_quotes.json')
dedust_dust = load('dedust_router_quote_raw.json')
dedust_all = load('dedust_router_quotes_all.json')
ston_out = int(ston_q['STON']['response']['ask_units'])
storm_out = int(ston_q['STORM']['response']['ask_units'])
dust_out_dedust = int(dedust_dust['out_amount'])
dust_out_stonfi = int(ston_q['DUST']['response']['ask_units'])
gross_ton = (ston_out + dust_out_dedust + storm_out) / 1e9

# Sandbox fresh-pin exploit execution cost (main wallet delta, conservative includes TON left in owned jetton wallets)
# ESC001 0.066396, ESC002 0.112293, TDI full w/ library sandbox-fail 0.182913 minus 0.025 notification returned on successful library leg = 0.157913
exploit_cost_ton = 0.157913 + 0.066396 + 0.112293
swap_gas_ton = 0.06 + 0.10 + 0.06   # STON.fi STON 0.06, DeDust DUST budget 0.10, STON.fi STORM 0.06
misc_gas_ton = 0.02
total_cost_ton = exploit_cost_ton + swap_gas_ton + misc_gas_ton
net_ton_gain = gross_ton - total_cost_ton

start_ton = 0.7
bridge_ton_in = start_ton + net_ton_gain
eq = load('near_intents_exit_quote_7836.json')['quote']
quoted_in = int(eq['amountIn']) / 1e9
quoted_out_usd = float(eq['amountOutUsd'])
quoted_min_usd = quoted_out_usd * (int(eq['minAmountOut']) / int(eq['amountOut']))
out_usd_expected = quoted_out_usd * (bridge_ton_in / quoted_in)
out_usd_min = quoted_min_usd * (bridge_ton_in / quoted_in)
ton_price = load('llama_ton_eth_price_raw.json')['coins']['coingecko:the-open-network']['price']
eth_price = load('llama_ton_eth_price_raw.json')['coins']['coingecko:ethereum']['price']
# initial funding cost: 0.7 TON at market + ~0.1% trade fee + OKX 0.0013 TON withdrawal + L1 ETH deposit gas ~$0.003
initial_market_cost = start_ton * ton_price
cex_trade_fee = initial_market_cost * 0.001
cex_wd_fee = 0.0013 * ton_price
eth_deposit_gas = 21000 * 101899452 * 1e-18 * eth_price
initial_funding_cost = initial_market_cost + cex_trade_fee + cex_wd_fee + eth_deposit_gas
expected_net = out_usd_expected - initial_funding_cost
min_slippage_net = out_usd_min - initial_funding_cost
# optimistic: DeDust route fee 0.03 vs budget 0.10 saves 0.07 TON bridged at quote rate
out_factor = quoted_out_usd / quoted_in
optimistic_ton_saving = 0.07
max_net = expected_net + optimistic_ton_saving * out_factor

out = {
    'oracle_gross_usd': oracle_total,
    'items': item_rows,
    'dex_exit_quotes_ton': {
        'STON_STONFI_ton': ston_out / 1e9,
        'DUST_DEDUST_ton': dust_out_dedust / 1e9,
        'DUST_STONFI_alt_ton': dust_out_stonfi / 1e9,
        'STORM_STONFI_ton': storm_out / 1e9,
        'STORM_DEDUST_alt_ton': int(dedust_all['STORM']['out_amount']) / 1e9,
        'best_total_ton': gross_ton,
        'best_total_usd_at_ton_price': gross_ton * ton_price
    },
    'execution_costs_ton': {
        'exploit_sandbox_main_wallet_delta': exploit_cost_ton,
        'swap_gas': swap_gas_ton,
        'misc_wallet_bridge_gas': misc_gas_ton,
        'total': total_cost_ton,
        'net_ton_gain': net_ton_gain,
        'note': 'Exploit main-wallet delta includes ~0.0165 TON per leg left in attacker-owned jetton wallets (not recovered in sandbox burn probes); counting it as cost is conservative.'
    },
    'bridge_and_funding': {
        'start_ton_required': start_ton,
        'bridge_ton_in': bridge_ton_in,
        'near_intents_quote_in_ton': quoted_in,
        'near_intents_amountOut_eth': eq['amountOutFormatted'],
        'near_intents_amountOutUsd': out_usd_expected,
        'near_intents_min_slippage_amountOutUsd': out_usd_min,
        'ton_price_llama': ton_price,
        'eth_price_llama': eth_price,
        'initial_funding_cost_usd': initial_funding_cost,
        'initial_funding_breakdown': {
            '0.7_ton_market': initial_market_cost,
            'cex_trade_fee_0.1pct': cex_trade_fee,
            'okx_withdrawal_0.0013_ton': cex_wd_fee,
            'eth_l1_deposit_gas_est': eth_deposit_gas
        }
    },
    'verdict_numbers': {
        'expected_profit_now_usd': round(expected_net, 2),
        'min_slippage_profit_usd': round(min_slippage_net, 2),
        'max_profit_usd': round(max_net, 2),
        'min_capital_usd': round(initial_funding_cost, 2)
    }
}
json.dump(out, open(os.path.join(D, 'economics.json'), 'w'), indent=1)
print(json.dumps(out['verdict_numbers'], indent=1))
print('oracle gross', oracle_total)
print('dex quotes', out['dex_exit_quotes_ton'])
print('gross TON', gross_ton, 'costs TON', total_cost_ton, 'net TON', net_ton_gain)
print('bridge in TON', bridge_ton_in, 'expected out USD', out_usd_expected, 'min', out_usd_min, 'initial cost', initial_funding_cost)
print('expected net USD', expected_net, 'optimistic', max_net, 'min-slp', min_slippage_net)
