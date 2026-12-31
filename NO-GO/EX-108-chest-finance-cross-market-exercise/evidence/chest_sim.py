import json, urllib.request, base64, struct, time, sys
from solders.pubkey import Pubkey
from solders.hash import Hash
from solders.instruction import Instruction, AccountMeta
from solders.message import Message
from solders.transaction import Transaction
from solders.signature import Signature
RPC='https://api.mainnet-beta.solana.com'
P=Pubkey.from_string
PROG=P('E9vP6o8Cn77GZqnbhQjagXjFChda9f4KtDsa9TrsB37t')
STATE=P('4Temug2WauKKZGGs93P4W37nQ9JUMCMYKemVnB7mwMhd')
STATE_SIGNER=P('3SGP67y3XAxZivaz2peNTxS6E44cQXErnEMyBXaCeT2n')
MARKETS=P('616XMUJQM9qfseWYSouYa67AL4ubmmGCWG16j8kFMfvq')
CHEST=P('6euP7UwiBgyBBXzQxNHLhpWFXHcB5NdX1k6YbAv6p27t')
TOKEN_PROGRAM=P('TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA')
SYSTEM_PROGRAM=P('11111111111111111111111111111111')
FEE_PAYER=P('9UwSF2gPqzssisA94NoQgzEyDmW2KPGAGBi4o34FK6pH')
def rpc(method,params):
    for _ in range(5):
        try:
            body=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode()
            req=urllib.request.Request(RPC,data=body,headers={'content-type':'application/json'})
            return json.loads(urllib.request.urlopen(req,timeout=60).read())
        except Exception as e:
            print('retry',e); time.sleep(2)
    raise RuntimeError('rpc failed')
def meta(k,w=False,s=False): return AccountMeta(pubkey=(k if isinstance(k,Pubkey) else P(k)),is_writable=w,is_signer=s)
def exercise(chest, mint, ctoken, authority, dest, vault, amount):
    metas=[meta(STATE),meta(STATE_SIGNER,True),meta(authority,s=True),meta(dest,True),meta(MARKETS,True),meta(chest,True),meta(vault,True),meta(ctoken,True),meta(mint,True),meta(TOKEN_PROGRAM),meta(SYSTEM_PROGRAM)]
    data=bytes.fromhex('542bf1998629509f')+struct.pack('<Q',amount)
    return Instruction(PROG,data,metas)
def simulate(ix,label):
    bh=Hash.from_string(rpc('getLatestBlockhash',[])['result']['value']['blockhash'])
    msg=Message.new_with_blockhash([ix],FEE_PAYER, bh)
    tx=Transaction.populate(msg,[Signature.default()]*msg.header.num_required_signatures)
    raw=base64.b64encode(bytes(tx)).decode()
    out=rpc('simulateTransaction',[raw,{"encoding":"base64","sigVerify":False,"replaceRecentBlockhash":True}])
    v=out['result']['value']
    print('===',label)
    print('err:',v['err'],'units:',v.get('unitsConsumed'))
    for l in v.get('logs',[]):
        if 'Program log' in l: print(' ',l)
    print('postTokenBalances:',json.dumps(v.get('postTokenBalances'),indent=1)[:3000])
    return {'label':label,'result':out}
if __name__=='__main__':
    res=[]
    # control matching mint with 2HCaf
    res.append(simulate(exercise(str(CHEST),'FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa','9g4Wk1wBvjJDQnPZRKZ85XavRqLLJ6D1HYdFLMxpq987','2HCafVrE1G6HYg3DcBnHgQ6nVjxVv3RaVE57U5cb1HnW','5nyuS2FzeT4pa8pVsrbnawohC5FXqkijRqUnBMFAvDBF','5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M',1000000),'control matching FRgVZW 2HCaf chest6euP -> CASH'))
    # mismatch mint 79BUf (8jE1 Active chest) held by 7b48D8
    res.append(simulate(exercise(str(CHEST),'79BUf27v6z5YZp1QTbPEq7nqp3EXfeFGqTPbghRRnvTy','BWvqPvRruDaPGeCWf4Hnp8JN39VbbG7qfBmBvnNtmYrQ','7b48D8Gg1tuA1mXs5nqxJHCpN2izS4SNBmx4HiRNapom','5nyuS2FzeT4pa8pVsrbnawohC5FXqkijRqUnBMFAvDBF','5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M',1000000),'mismatch mint 79BUf (8jE1 tokens) chest6euP -> CASH'))
    # mismatch mint FRgVZW with 7b48D8 (control)
    res.append(simulate(exercise(str(CHEST),'FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa','DynNoi6HjeTQ3GR1prZ1ksRxfWCpx3f7mJmPk8ZETJNV','7b48D8Gg1tuA1mXs5nqxJHCpN2izS4SNBmx4HiRNapom','5nyuS2FzeT4pa8pVsrbnawohC5FXqkijRqUnBMFAvDBF','5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M',1000000),'control FRgVZW 7b48D8 chest6euP -> CASH'))
    open('execution-campaign/reports/EX-108-chest-finance-cross-market-exercise/evidence/sim_mismatch_test.json','w').write(json.dumps(res,indent=1))
