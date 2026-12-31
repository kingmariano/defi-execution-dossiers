#!/usr/bin/env python3
"""Compute EX-155 all-in economics from saved live state + fresh market reads. Read-only."""
import json, urllib.request, base64, os, datetime
OUT = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(OUT))))  # not used
ALG='https://mainnet-api.algonode.cloud'; IDX='https://mainnet-idx.algonode.cloud'
def get(u, timeout=30):
    req=urllib.request.Request(u,headers={'User-Agent':'Mozilla/5.0','Accept':'application/json'})
    return json.loads(urllib.request.urlopen(req,timeout=timeout).read())
def b64u(b): return base64.b64decode(b)
live=json.load(open(os.path.join(OUT,'live_state_final.json')))
sim=json.load(open(os.path.join(OUT,'exploit_simulation_final.json')))
summary=sim['summary']
targets=live['targets']
# unique assets and apps
assets_by_id={}
for t in targets:
    for a in t.get('asset_holdings',[]):
        assets_by_id.setdefault(a['asset_id'],0)
        assets_by_id[a['asset_id']]+=0
uniq_assets=sorted(assets_by_id)
tokens={int(k):int(v) for k,v in summary['tokens_closed'].items()}
# market reads
prices=get('https://coins.llama.fi/prices/current/coingecko:algorand,coingecko:ethereum,coingecko:bitcoin,coingecko:wrapped-bitcoin')
P_ALGO=prices['coins']['coingecko:algorand']['price']
P_ETH=prices['coins']['coingecko:ethereum']['price']
P_WBTC=prices['coins']['coingecko:wrapped-bitcoin']['price']
# asset info
asset_info={}
for aid in sorted(set(list(tokens.keys())+[2614982724,31566704,887406851,1058926737])):
    try:
        a=get(f'{IDX}/v2/assets/{aid}')['asset']['params']
        asset_info[str(aid)]={'name':a.get('name'),'unit':a.get('unit-name'),'decimals':a.get('decimals'),'total':a.get('total'),'creator':a.get('creator')}
    except Exception as e:
        asset_info[str(aid)]={'error':str(e)[:120]}
# pool reads for deep pools (Tinyman v1.1, local state app 1002541853)
pool_addresses={'ALPA_ALGO':'CX3B46YCHWUQY3ZF34LZCOX45FUBOLV2GA5WCKHBWZD6QWCOY2RXYAM7JE',
                'USDC_ALGO':'2PIFZW53RHCSFSYMCFUBW4XOCXOMB7XOYQSQ6KGT3KVGJTL4HM6COZRNMM',
                'WBTC_ALGO':'J5ILI5RQGUAXSTATLZKVR5DD5RPANXPFPTDIYYXURWIK42JBGWS3HAWRTI',
                'WETH_ALGO':'YTKHYGTTWZADGXJ3NC5R4MQJB64XUL5OEMXDOO23UKVGQSWKOSG2MRVZ6M'}
pools={}
for name,addr in pool_addresses.items():
    ac=get(f'{ALG}/v2/accounts/{addr}')
    ls={}
    for l in ac.get('apps-local-state',[]):
        if l['id']==1002541853:
            for kv in l['key-value']:
                k=base64.b64decode(kv['key']).decode('utf-8','replace')
                ls[k]=kv['value'].get('uint') if kv['value'].get('uint') is not None else kv['value'].get('bytes')
    pools[name]={'address':addr,'algo':ac.get('amount'),'assets':ac.get('assets',[]),'local_state':ls}
# DEX screener pairs for all tokens
pairs={}
for aid in sorted(tokens.keys()):
    if aid in (2614982724,31566704,1058926737): continue
    try:
        p=get(f'https://api.dexscreener.com/latest/dex/tokens/{aid}')
        ps=p.get('pairs') or []
        # pick pair with max liquidity usd
        ps=sorted(ps,key=lambda x:-(x.get('liquidity') or {}).get('usd') or 0)
        pairs[str(aid)]=ps[:3]
    except Exception as e:
        pairs[str(aid)]={'error':str(e)[:120]}
# Ethereum block/gas
eth_block=get('https://ethereum-rpc.publicnode.com') if False else None
req=urllib.request.Request('https://ethereum-rpc.publicnode.com',data=json.dumps({"jsonrpc":"2.0","id":1,"method":"eth_getBlockByNumber","params":["latest",False]}).encode(),headers={'content-type':'application/json','User-Agent':'Mozilla/5.0'})
eb=json.loads(urllib.request.urlopen(req,timeout=20).read())['result']
eth_gas_wei=int(eb['baseFeePerGas'],16)
eth_block_info={'number':int(eb['number'],16),'hash':eb['hash'],'baseFeePerGas_wei':eth_gas_wei,'timestamp':int(eb['timestamp'],16)}
# swap math helper constant product with fee bps
def swap_out(dx, r_in, r_out, fee_bps):
    dx_eff = dx * (10000 - fee_bps) / 10000.0
    return r_out * dx_eff / (r_in + dx_eff)
fee_bps=36  # raw local state total_fee_share=36 -> 0.36% conservative
# 1) ALPA -> ALGO using pool local reserves
p=pools['ALPA_ALGO']['local_state']
alpa_in=tokens.get(2614982724,0)
alpa_algo_out=swap_out(alpa_in, p['asset_1_reserves'], p['asset_2_reserves'], fee_bps) / 1e6
# 2) USDC -> ALGO
p=pools['USDC_ALGO']['local_state']
usdc_in=tokens.get(31566704,0)
usdc_algo_out=swap_out(usdc_in, p['asset_1_reserves'], p['asset_2_reserves'], fee_bps) / 1e6
# 3) other tokens -> USD via deepest DEX screener pair (fee 0.36% + impact approx)
token_values={}
for aid,raw in sorted(tokens.items(), key=lambda kv:-kv[1]):
    aid=str(aid)
    info=asset_info.get(aid,{})
    dec=info.get('decimals',6) if info.get('decimals') is not None else 6
    human=raw/(10**dec)
    if aid=='2614982724':
        token_values[aid]={'units':human,'usd_realizable':alpa_algo_out*P_ALGO,'algo_out':alpa_algo_out,'method':'Tinyman v1.1 ALPA/ALGO swap (0.36% pool fee)'}
        continue
    if aid=='31566704':
        token_values[aid]={'units':human,'usd_realizable':usdc_algo_out*P_ALGO,'algo_out':usdc_algo_out,'method':'Tinyman v1.1 USDC/ALGO swap (0.36% pool fee)'}
        continue
    if aid in ('2400334372','3310741258','2407983374'):
        token_values[aid]={'units':human,'usd_realizable':0.0,'method':'not counted: cAlgo redemption contract app 2780414170 balance 1.2991 ALGO vs 857,132.74 ALGO accounted, DEX pairs 0; cCOMPX pairs 0 (Orbital redeem unverified, <$0.006); PLP balance 0'}
        continue
    ps=pairs.get(aid) or []
    if not isinstance(ps,list) or not ps:
        token_values[aid]={'units':human,'usd_realizable':0.0,'method':'no observable DEX pair'}
        continue
    best=ps[0]
    price=float(best.get('priceUsd') or 0)
    liq=(best.get('liquidity') or {}).get('usd') or 0
    gross=human*price
    impact=gross/(liq/2) if liq else 1.0
    net=gross*(1-0.0036-max(0,impact))
    token_values[aid]={'units':human,'price_usd':price,'liquidity_usd':liq,'pair':best.get('pairAddress'),'dex':best.get('dexId'),'gross_usd':gross,'est_impact':impact,'usd_realizable':max(0,net),'method':'DEX spot minus 0.36% fee and estimated constant-product impact'}
# tiny tokens total USD
tiny_usd=sum(v['usd_realizable'] for k,v in token_values.items() if k not in ('2614982724','31566704'))
tiny_algo_eq=tiny_usd/P_ALGO
# aggregate ALGO for final WBTC swap: net ALGO from drain + ALPA algo out + USDC algo out + tiny algo eq
total_pay=summary['total_pay_microalgo']/1e6
group_fees=summary['total_group_fees_microalgo']/1e6
# Algorand overhead: opt-in fees (unique assets), close/swap txn fees (~2 txns per asset), wormhole fee
n_assets=len(uniq_assets)
optin_fees=n_assets*0.001
close_swap_fees=n_assets*0.002  # conservative: 2 txns per asset at 0.001 ALGO
wormhole_algorand_fee=0.01
algo_overhead=optin_fees+close_swap_fees+wormhole_algorand_fee
net_algo_drain=total_pay-group_fees-algo_overhead
aggregate_algo=net_algo_drain+alpa_algo_out+usdc_algo_out+tiny_algo_eq
# final swap ALGO -> WBTC via WBTC/ALGO pool
p=pools['WBTC_ALGO']['local_state']
wbtc_raw_out=swap_out(int(aggregate_algo*1e6), p['asset_2_reserves'], p['asset_1_reserves'], fee_bps)
wbtc_out=wbtc_raw_out/1e8
wbtc_usd_out=wbtc_out*P_WBTC
# Ethereum gas for Wormhole redeem (estimate 180k) + WBTC approve (50k) + Uniswap swap (180k) = 410k gas
eth_gas_est=410000
eth_gas_usd=eth_gas_est*eth_gas_wei*1e-18*P_ETH
# Uniswap v3 WBTC->WETH fee 0.05% (conservative 0.3% alternative counted)
uni_fee_usd=wbtc_usd_out*0.003  # conservative 0.30% AMM fee
# Wormhole protocol fee = 0 per WTT docs; Algorand fee included above
net_usd=wbtc_usd_out - eth_gas_usd - uni_fee_usd
gross_usd=total_pay*P_ALGO + alpa_algo_out*P_ALGO + usdc_algo_out*P_ALGO + tiny_usd
# funding/capital
bootstrap_algo=0.1+0.1+0.006+0.001+0.002  # base + first asset opt-in + first group fee + opt-in fee + buffer
bootstrap_usd=bootstrap_algo*P_ALGO
cex_min_order_usd=0.50  # Kraken ALGOUSD costmin from AssetPairs live
funding_min_usd=cex_min_order_usd + eth_gas_usd
out={
 'market_reads':{'prices':prices,'eth_block':eth_block_info,'algo_pin_round':live['pinned_round'],'algo_block':live['block']},
 'tokens_closed_raw':{str(k):v for k,v in tokens.items()},
 'unique_asset_count':n_assets,'unique_assets':uniq_assets,
 'asset_info':asset_info,'pools':pools,'dex_pairs':pairs,
 'token_values':token_values,
 'algo_math':{
   'total_pay_algo':total_pay,'group_fees_algo':group_fees,'algo_overhead_algo':algo_overhead,
   'optin_fees_algo':optin_fees,'close_swap_est_algo':close_swap_fees,'wormhole_algorand_fee_algo':wormhole_algorand_fee,
   'net_algo_drain':net_algo_drain,'alpa_algo_out':alpa_algo_out,'usdc_algo_out':usdc_algo_out,'tiny_algo_equiv':tiny_algo_eq,
   'aggregate_algo_for_exit':aggregate_algo,'wbtc_out':wbtc_out,'wbtc_usd_out':wbtc_usd_out,
   'fee_bps_used':fee_bps,'pool_reserves':{k:v['local_state'] for k,v in pools.items()}
 },
 'usd':{
   'P_ALGO':P_ALGO,'P_ETH':P_ETH,'P_WBTC':P_WBTC,
   'gross_usd':gross_usd,'wbtc_usd_out':wbtc_usd_out,'eth_gas_est_gas':eth_gas_est,'eth_gas_usd':eth_gas_usd,
   'uniswap_fee_usd':uni_fee_usd,'net_usd_after_costs':net_usd,
   'tiny_tokens_usd':tiny_usd,'alpa_usd':alpa_algo_out*P_ALGO,'usdc_usd':usdc_algo_out*P_ALGO,
   'bootstrap_algo':bootstrap_algo,'bootstrap_usd':bootstrap_usd,
   'cex_min_order_usd':cex_min_order_usd,'funding_min_usd':funding_min_usd
 }
}
json.dump(out,open(os.path.join(OUT,'calculations.json'),'w'),indent=1)
print(json.dumps(out['usd'],indent=1))
print(json.dumps(out['algo_math'],indent=1))
print('token values non-zero:')
for k,v in token_values.items():
 if v['usd_realizable']>0: print(k,v)
