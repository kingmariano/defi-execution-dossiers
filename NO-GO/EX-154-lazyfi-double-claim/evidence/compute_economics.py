#!/usr/bin/env python3
import json, os
OUT=os.path.dirname(os.path.abspath(__file__))
d=json.load(open(os.path.join(OUT,'live_state.json')))
P_NEAR=d['market_prices']['coins']['coingecko:near']['price']
P_BTC=d['market_prices']['coins']['coingecko:bitcoin']['price']
acct=d['view_account']['result']
storage_usage=int(acct['storage_usage'])
storage_lock=storage_usage*10**19
amount=int(acct['amount'])
liquid=amount-storage_lock
ft={}
for x in d['ft_balances']:
    raw=int(json.loads(x['live_balance_raw'])) if x.get('live_balance_raw') else 0
    dec=x.get('decimals') or 0
    ft[x['contract']]={'symbol':x['symbol'],'raw':raw,'decimals':dec,'units':raw/(10**dec) if dec else raw}
max_near_usd=liquid/1e24*P_NEAR
usdt=ft['dac17f958d2ee523a2206206994597c13d831ec7.factory.bridge.near']['units']
usdc=ft['a0b86991c6218b36c1d19d4a2e9eb0ce3606eb48.factory.bridge.near']['units']
wbtc=ft['2260fac5e5542a773aa44fbcfedf7c193bc2c599.factory.bridge.near']['units']
max_single_payload_near_usd=max_near_usd
max_multi_usd=max_near_usd+usdt+usdc+wbtc*P_BTC
out={
 'pinned_height':d['latest_height'],'pinned_block_hash':d['latest_block_hash'],'latest_block_time':d['latest_block_time'],
 'account_amount_yocto':str(amount),'storage_usage_bytes':storage_usage,'storage_lock_yocto':str(storage_lock),
 'liquid_near_yocto':str(liquid),'liquid_near':liquid/1e24,'P_NEAR':P_NEAR,'P_BTC':P_BTC,
 'max_single_payload_near_usd':max_single_payload_near_usd,
 'max_multi_payload_gross_usd':max_multi_usd,
 'ft_balances':ft,
 'usdt_usd':usdt,'usdc_usd':usdc,'wbtc_usd':wbtc*P_BTC,
 'code_hash':d['view_code_meta']['hash'],'wasm_bytes':d['view_code_meta']['wasm_bytes'],
 'gas_note':'Historical get_rewards tx gas fee ~0.00143 NEAR (tx_one receipt); 10-action batch gas dust; protocol gas_limit 1e15 (1000 TGas) per tx'
}
json.dump(out,open(os.path.join(OUT,'calculations.json'),'w'),indent=1)
print(json.dumps(out,indent=1))
