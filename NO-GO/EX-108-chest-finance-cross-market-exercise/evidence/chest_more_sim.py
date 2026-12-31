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
    body=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode()
    req=urllib.request.Request(RPC,data=body,headers={'content-type':'application/json','user-agent':'Mozilla/5.0'})
    for i in range(6):
        try:
            return json.loads(urllib.request.urlopen(req,timeout=60).read())
        except Exception as e:
            print('retry',method,e); time.sleep(5)
    raise RuntimeError('rpc failed')
def meta(k,w=False,s=False): return AccountMeta(pubkey=(k if isinstance(k,Pubkey) else P(k)),is_writable=w,is_signer=s)
def exercise(mint, ctoken, authority, dest, vault, amount):
    metas=[meta(STATE),meta(STATE_SIGNER,True),meta(authority,s=True),meta(dest,True),meta(MARKETS,True),meta(CHEST,True),meta(vault,True),meta(ctoken,True),meta(mint,True),meta(TOKEN_PROGRAM),meta(SYSTEM_PROGRAM)]
    data=bytes.fromhex('542bf1998629509f')+struct.pack('<Q',amount)
    return Instruction(PROG,data,metas)
def simulate(ix,label):
    b=rpc('getLatestBlockhash',[{'commitment':'finalized'}])
    bh=Hash.from_string(b['result']['value']['blockhash'])
    msg=Message.new_with_blockhash([ix],FEE_PAYER,bh)
    tx=Transaction.populate(msg,[Signature.default()]*msg.header.num_required_signatures)
    raw=base64.b64encode(bytes(tx)).decode()
    out=rpc('simulateTransaction',[raw,{"encoding":"base64","sigVerify":False,"replaceRecentBlockhash":True}])
    v=out['result']['value']
    print('===',label)
    print('err:',v['err'],'units:',v.get('unitsConsumed'))
    for l in v.get('logs',[]):
        if 'Program log' in l or 'failed' in l: print(' ',l)
    return {'label':label,'result':out}
out=[]
# full drain CASH using holder 2HCaf
out.append(simulate(exercise('FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa','9g4Wk1wBvjJDQnPZRKZ85XavRqLLJ6D1HYdFLMxpq987','2HCafVrE1G6HYg3DcBnHgQ6nVjxVv3RaVE57U5cb1HnW','5nyuS2FzeT4pa8pVsrbnawohC5FXqkijRqUnBMFAvDBF','5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M',387211457188),'FULL drain CASH vault from holder 2HCaf'))
# full drain FIDA using holder 2HCaf
out.append(simulate(exercise('FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa','9g4Wk1wBvjJDQnPZRKZ85XavRqLLJ6D1HYdFLMxpq987','2HCafVrE1G6HYg3DcBnHgQ6nVjxVv3RaVE57U5cb1HnW','9miTRpmrJwWgzyuTZpgCLMEEweQruYHEQV4C5Pv7Ndbb','Jz2wQCLRS83rh28zckkJ5xNEynP8R9mUmpiurVimFzw',2316543788),'FULL drain FIDA vault from holder 2HCaf'))
# negative control: wrong authority (not token owner)
out.append(simulate(exercise('FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa','9g4Wk1wBvjJDQnPZRKZ85XavRqLLJ6D1HYdFLMxpq987','9UwSF2gPqzssisA94NoQgzEyDmW2KPGAGBi4o34FK6pH','5nyuS2FzeT4pa8pVsrbnawohC5FXqkijRqUnBMFAvDBF','5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M',1000000),'NEGATIVE wrong authority (not token account owner)'))
open('execution-campaign/reports/EX-108-chest-finance-cross-market-exercise/evidence/sim_full_and_negative.json','w').write(json.dumps(out,indent=1))
