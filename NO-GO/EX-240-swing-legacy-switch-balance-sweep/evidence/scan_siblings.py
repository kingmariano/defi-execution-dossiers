import json,urllib.request,time,sys
CLS='research/campaigns/remaining-defi-categories/waves/wave_33/work/swing/evidence/swing_contract_classification.json'
d=json.load(open(CLS))
rpc={
 'polygon':('https://polygon-bor-rpc.publicnode.com','0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270',['WETH:0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619','USDCe:0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174','USDC:0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359','USDT:0xc2132D05D31c914a87C6611C10748AEb04B58e8F','DAI:0x8f3Cf7ad23Cd3CaDbD9735AFf958023239c6A063']),
 'bsc':('https://bsc-rpc.publicnode.com','0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c',['WETH:0x2170Ed0880ac9A755fd29B2688956BD959F933F8','USDC:0x8AC76a51cc950d9822D68b83fE1Ad97B32Cd580d','USDT:0x55d398326f99059fF775485246999027B3197955','BUSD:0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56']),
 'avalanche':('https://avalanche-c-chain-rpc.publicnode.com','0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7',['WETH:0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB','USDC:0xB97EF9Ef8734C71904D8002F8b6Bc66Dd9c48a6E','USDT:0x9702230A8Ea53601f5cD2dc00fDBc13d4dF4A8c7']),
 'ethereum':('https://ethereum-rpc.publicnode.com','0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2',['USDC:0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48','USDT:0xdAC17F958D2ee523a2206206994597C13D831ec7']),
 'gnosis':('https://gnosis-rpc.publicnode.com','0xe91D153E0b41518A2Ce8Dd3D7944Fa863463a97d',['USDC:0xDDAfbb505ad214D7b80b1f830fcCc89B60fb7A83','WETH:0x6A023CCd1ff6F2045C3309768eAd9E68F978f6e1']),
 'arbitrum':('https://arbitrum-one-rpc.publicnode.com','0x82aF49447D8a07e3bd95BD0d56f35241523fBab1',['USDC:0xaf88d065e77c8cC2239327C5EDb3A432268e5831','USDCe:0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8','USDT:0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9']),
 'optimism':('https://optimism-rpc.publicnode.com','0x4200000000000000000000000000000000000006',['USDC:0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85','USDT:0x94b008aA00579c1307B0EF2c499aD98a8ce58e58']),
}
def rpc_batch(url,reqs):
    out=[]
    for i in range(0,len(reqs),25):
        chunk=reqs[i:i+25]
        data=json.dumps([{'jsonrpc':'2.0','id':j,'method':m,'params':p} for j,(m,p) in enumerate(chunk)]).encode()
        for attempt in range(8):
            try:
                req=urllib.request.Request(url,data=data,headers={'content-type':'application/json'})
                res=json.load(urllib.request.urlopen(req,timeout=60))
                if not isinstance(res,list) or len(res)!=len(chunk) or not all('id' in x for x in res):
                    raise Exception('bad batch '+str(res)[:120])
                out.extend(sorted(res,key=lambda x:x['id']))
                break
            except Exception as e:
                if attempt==7: raise
                time.sleep(1.5*(attempt+1))
        time.sleep(0.3)
    return out
def hexaddr(a): return '0x'+a.lower().replace('0x','').rjust(40,'0')
allres={}
for chain,(url,wrapped,toks) in rpc.items():
    addrs=[hexaddr(x['addr']) for x in d if x['chain']==chain]
    if not addrs: continue
    # get block
    b=rpc_batch(url,[('eth_blockNumber',[])])[0]['result']
    pin=int(b,16)
    token_list=[wrapped]+[t.split(':')[1] for t in toks]
    names=['WRAPPED']+[t.split(':')[0] for t in toks]
    reqs=[('eth_getBalance',[a,hex(pin)]) for a in addrs]
    for tok in token_list:
        for a in addrs:
            data='0x70a08231'+a[2:].rjust(64,'0')
            reqs.append(('eth_call',[{'to':tok,'data':data},hex(pin)]))
    res=rpc_batch(url,reqs)
    vals=res[:len(addrs)]
    n=len(addrs)
    nonzero=[]
    for i,a in enumerate(addrs):
        rec={'addr':a,'native':int(vals[i].get('result','0x0'),16)}
        for k,tok in enumerate(token_list):
            r=res[n+k*n+i].get('result')
            rec[names[k]]=int(r,16) if r and r!='0x' else 0
        if rec['native']>0 or any(rec[nm]>0 for nm in names):
            nonzero.append(rec)
    allres[chain]={'pin':pin,'n_addr':n,'nonzero':nonzero}
    print(chain,'pin',pin,'scan',n,'nonzero',len(nonzero),flush=True)
    for r in nonzero:
        print(' ',r,flush=True)
json.dump(allres,open('/tmp/ex240/scan_result.json','w'),indent=1)
