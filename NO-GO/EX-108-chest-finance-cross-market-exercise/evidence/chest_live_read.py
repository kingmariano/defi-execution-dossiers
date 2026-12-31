import json, urllib.request, time, base64, hashlib, struct, os
RPC='https://api.mainnet-beta.solana.com'
OUT='execution-campaign/reports/EX-108-chest-finance-cross-market-exercise/evidence'
def rpc(method,params):
    for i in range(5):
        try:
            body=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode()
            req=urllib.request.Request(RPC,data=body,headers={'content-type':'application/json'})
            return json.loads(urllib.request.urlopen(req,timeout=60).read())
        except Exception as e:
            print('retry',method,e); time.sleep(2)
    raise RuntimeError(method)
res={}
slot=rpc('getSlot',[{'commitment':'finalized'}])['result']; res['slot']=slot
bh=rpc('getBlockHeight',[{'commitment':'finalized'}])['result']; res['blockHeight']=bh
print('slot',slot,'bh',bh)
res['blockhash']=rpc('getLatestBlockhash',[{'commitment':'finalized'}])['result']
addr={
 'program':'E9vP6o8Cn77GZqnbhQjagXjFChda9f4KtDsa9TrsB37t',
 'programdata':'9VbjQJKRHubCAGm8JrkGgv23RxE24p6PE4mDD5Z89JrG',
 'upgrade_authority':'HrKUXg8SQKZZeBvCaoL8J5xSyHbUetwG6Y9RR8XLfMLD',
 'state':'4Temug2WauKKZGGs93P4W37nQ9JUMCMYKemVnB7mwMhd',
 'state_signer':'3SGP67y3XAxZivaz2peNTxS6E44cQXErnEMyBXaCeT2n',
 'markets':'616XMUJQM9qfseWYSouYa67AL4ubmmGCWG16j8kFMfvq',
 'chest_6euP':'6euP7UwiBgyBBXzQxNHLhpWFXHcB5NdX1k6YbAv6p27t',
 'contract_mint':'FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa',
 'holder_2HCaf_acc':'9g4Wk1wBvjJDQnPZRKZ85XavRqLLJ6D1HYdFLMxpq987',
 'holder_2HCaf_owner':'2HCafVrE1G6HYg3DcBnHgQ6nVjxVv3RaVE57U5cb1HnW',
 'holder_7b48D8_acc':'DynNoi6HjeTQ3GR1prZ1ksRxfWCpx3f7mJmPk8ZETJNV',
 'holder_7b48D8_owner':'7b48D8Gg1tuA1mXs5nqxJHCpN2izS4SNBmx4HiRNapom',
 'vault_cash':'5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M',
 'vault_fida':'Jz2wQCLRS83rh28zckkJ5xNEynP8R9mUmpiurVimFzw',
 'vault_soeth':'DWstpcgQ1MzUDms9oBE2Re5NW9mMVaWgZgM9mohoWqQY',
 'vault_sobtc':'6C2Je5YqUzymSQx5zjatSnbcxhZAf8i4vmpgDoF2Fwgx',
 'vault_msol':'HMxCCyETQGQcjZBh3nbDsWXwGQnUgUjpi2uVt3iWsvyb',
 'vault_usdc':'46WZrsJ2ofrhQieRmxDyKN1h9uc9BFUTScpmD2NekMPQ',
 'vault_extra_usdc':'A5d3GSm8KpoGB7RTKMR1W2VakB3mwCdv7EgBvQwRuLX',
 'vault_sol_placeholder':'2HYkYwt1Wm5Z4VhceL3V2ibLzuJL67zqzQxVgJs8HFV1',
}
res['accounts']={}
for name,a in addr.items():
    r=rpc('getAccountInfo',[a,{'encoding':'base64','commitment':'finalized'}])
    v=r.get('result',{}).get('value')
    item={'rpc':r,'address':a}
    if v is not None:
        data=base64.b64decode(v['data'][0])
        item['data_len']=len(data)
        item['data_sha256']=hashlib.sha256(data).hexdigest()
        item['data_hex']=data.hex()
        item['lamports']=v['lamports']; item['owner']=v['owner']; item['executable']=v['executable']
        item['rentEpoch']=v.get('rentEpoch')
    res['accounts'][name]=item
    print(name, item.get('data_len'), item.get('lamports'), item.get('owner'), item.get('data_sha256','')[:16])
# token balances
res['token_balances']={}
for name in ['vault_cash','vault_fida','vault_soeth','vault_sobtc','vault_msol','vault_usdc','vault_extra_usdc','holder_2HCaf_acc','holder_7b48D8_acc']:
    r=rpc('getTokenAccountBalance',[addr[name],{'commitment':'finalized'}])
    res['token_balances'][name]=r
    print(name, r.get('result',{}).get('value'))
# mint supply
res['mint_supply']=rpc('getTokenSupply',[addr['contract_mint'],{'commitment':'finalized'}])
# all 3SGP token accounts
res['signer_token_accounts']=rpc('getTokenAccountsByOwner',[addr['state_signer'],{'programId':'TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA'},{'encoding':'base64','commitment':'finalized'}])
print('signer token accounts',len(res['signer_token_accounts'].get('result',{}).get('value',[])))
# chest accounts via getProgramAccounts dataSize 184
res['chests_gpa']=rpc('getProgramAccounts',[addr['program'],{'encoding':'base64','commitment':'finalized','filters':[{'dataSize':184}]}])
print('chests',len(res['chests_gpa'].get('result',[])))
open(OUT+'/live_chain_state.json','w').write(json.dumps(res,indent=1))
print('saved')
