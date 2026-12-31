import json,urllib.request,urllib.error,time
RPC='https://robinhood.drpc.org'
def rpc(method,params):
    body=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode()
    req=urllib.request.Request(RPC,data=body,headers={'content-type':'application/json','user-agent':'Mozilla/5.0'})
    for i in range(5):
        try:
            return json.loads(urllib.request.urlopen(req,timeout=40).read())
        except Exception as e:
            print('retry',method,e); time.sleep(2)
    return {'error':'failed'}
def call(to,data,block):
    return rpc('eth_call',[{'to':to,'data':data},block])
out={}
b=rpc('eth_blockNumber',[])['result']; bn=int(b,16); out['blockNumber']=bn; out['blockHex']=b
blk=rpc('eth_getBlockByNumber',[b,False])['result']; out['block']=blk
print('pin block',bn,'hash',blk['hash'],'ts',int(blk['timestamp'],16))
out['chainId']=rpc('eth_chainId',[]); out['gasPrice']=rpc('eth_gasPrice',[])
factories={
 'V1':'0x653a69C1Fc844bf6596A322a05E07151E36F46f4',
 'V1b':'0xD952A74C85a2221a7DaB185c62cfD7EBa8C94AFC',
 'V2':'0xD69A9fDee44a42c8E614128FEda486128cB27222',
 'V3':'0x9A4a94Bd3aF6acF5567A3B22f264E08B0962B8c8',
 'V4':'0x42B1f2Fb09502b66Ae21769b3384a7788d020d73',
 'V5':'0x1bf83b71aAA0D8Bc05884C8494E86A3e1F9f0C28',
 'V6':'0x5383a6f2BF7c516A143AA501dd0dEE63262E9B3F',
 'V6b':'0xd861cb5DC71A0171E8F0f6586cADB069f3A35E4d',
 'V7':'0x4f85392EeFCC26775dA9D9bEc36f07d1B26E434B',
}
out['factories']={}
for name,addr in factories.items():
    d={'address':addr}
    code=rpc('eth_getCode',[addr,b]); d['code_len']=(len(code.get('result','0x'))-2)//2
    d['code_sha256']=__import__('hashlib').sha256(bytes.fromhex(code.get('result','0x')[2:])).hexdigest()
    d['balance_wei']=int(rpc('eth_getBalance',[addr,b]).get('result','0x0'),16)
    for fn,sel in [('ethUsdPrice','0x9478ab8c'),('totalLiveRealEth','0x325389ab'),('owner','0x8da5cb5b'),('WETH','0xad5c4648'),('uniFactory','0x0'),('router','0x0')]:
        if sel=='0x0': continue
        r=call(addr,sel,b)
        d[fn]=r.get('result') or r.get('error')
    # allTokens() dynamic
    d['allTokens_raw']=call(addr,'0x6ff97f1d',b)
    out['factories'][name]=d
    print(name,d['code_len'],d['balance_wei'],'ethUsd',int(d.get('ethUsdPrice','0x0') or '0x0',16) if isinstance(d.get('ethUsdPrice'),str) else d.get('ethUsdPrice'))
# graduated tokens known
grad=[
 {'factory':'V1','token':'0x36b4c795d171b713b5f04c4972b83487ec6a0e8e'},
 {'factory':'V1b','token':'0x56a98db16cf501b686c14ba00a5dec02e87083fa'},
 {'factory':'V2','token':'0xe1352b0177586e9f7c0fc145195fec9a6f014663'},
 {'factory':'V6b','token':'0xabb96a...'},
 {'factory':'V7','token':'0x75433ACd341afebA09C2118771dE613c539d4663'},
]
# Get full graduated list from rf_grad_tokens file
rf=json.load(open('research/campaigns/remaining-defi-categories/waves/wave_18/work/robinfun/rf_grad_tokens.json'))
out['grad_checks']=[]
for item in rf:
    fac=factories[item['factory']]; tok=item['token']
    d={'factory':item['factory'],'token':tok,'pair_expected':item.get('pair')}
    r=call(fac,'0x2cc3dc6e'+tok[2:].lower().rjust(64,'0'),b); d['curves_raw']=r
    rp=item.get('pair')
    if rp:
        d['pair_code_len']=(len(rpc('eth_getCode',[rp,b]).get('result','0x'))-2)//2
        d['pair_getReserves']=call(rp,'0x0902f1ac',b)
        d['pair_token0']=call(rp,'0x0dfe1681',b)
        d['pair_token1']=call(rp,'0xd21220a7',b)
        d['pair_balance_pair']=call(rp,'0x70a08231'+rp[2:].lower().rjust(64,'0'),b)
    out['grad_checks'].append(d)
    print('grad',item['factory'],tok,'curves',str(r)[:120],'reserves',d.get('pair_getReserves',{}).get('result','')[:80])
# staking eth
st='0x2ce2b3b7bc9a0093681fc280b1bf77c30db3f1a3'
out['staking_eth']={'address':st,'balance':int(rpc('eth_getBalance',[st,b]).get('result','0x0'),16),
 'totalEthOwed':call(st,'0x240f59a9',b),'rewardsDistribution':call(st,'0x3fc6df6e',b)}
print('staking',out['staking_eth'])
open('execution-campaign/reports/EX-109-robinfun-mint-from-nothing-reentrancy/evidence/live_chain_state.json','w').write(json.dumps(out,indent=1))
