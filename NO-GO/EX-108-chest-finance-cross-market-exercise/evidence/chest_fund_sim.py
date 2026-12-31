import json, urllib.request, base64, struct, time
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
TOKEN_PROGRAM=P('TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA')
SYSTEM_PROGRAM=P('11111111111111111111111111111111')
ATA_PROG=P('ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL')
FEE_PAYER=P('9UwSF2gPqzssisA94NoQgzEyDmW2KPGAGBi4o34FK6pH')
def rpc(method,params):
    for _ in range(6):
        try:
            body=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode()
            req=urllib.request.Request(RPC,data=body,headers={'content-type':'application/json'})
            return json.loads(urllib.request.urlopen(req,timeout=60).read())
        except Exception as e:
            print('retry',e); time.sleep(2)
    raise RuntimeError('rpc failed')
def meta(k,w=False,s=False): return AccountMeta(pubkey=(k if isinstance(k,Pubkey) else P(k)),is_writable=w,is_signer=s)
def ata(owner,mint):
    r=rpc('getProgramAccounts',[str(ATA_PROG),{'encoding':'base64','filters':[{'dataSize':165},{'memcmp':{'offset':0,'bytes':str(owner)}},{'memcmp':{'offset':0,'bytes':str(owner)}}]}])
    # just derive via getAssociatedTokenAddress not in solders? use getTokenAccountsByOwner instead
    return None
def find_ata(owner,mint):
    # derive PDA [owner, tokenprogram, mint] on ATA program
    seeds=[bytes(owner),bytes(TOKEN_PROGRAM),bytes(mint)]
    return Pubkey.find_program_address(seeds,ATA_PROG)[0]
def create_ata_ix(payer,owner,mint):
    ata=find_ata(owner,mint)
    metas=[meta(payer,True,True),meta(ata,True),meta(owner),meta(mint),meta(SYSTEM_PROGRAM),meta(TOKEN_PROGRAM)]
    return ata, Instruction(ATA_PROG,bytes([1]),metas)
def fund_ix(chest,mint,vault,authority,tokenAcc,cTokenAcc,contracts):
    metas=[meta(STATE),meta(STATE_SIGNER,True),meta(MARKETS,True),meta(authority,s=True),meta(tokenAcc,True),meta(cTokenAcc,True),meta(vault,True),meta(chest,True),meta(mint,True),meta(TOKEN_PROGRAM),meta(SYSTEM_PROGRAM)]
    data=bytes([0x5a,0xdc,0x92,0xbd,0x84,0x03,0x06,0x5c])+struct.pack('<Q',contracts)
    return Instruction(PROG,data,metas)
# We need exact discriminator for fund_chest; compute sha256("global:fund_chest")[:8]
import hashlib
print('fund disc', hashlib.sha256(b'global:fund_chest').digest()[:8].hex())
print('exercise disc', hashlib.sha256(b'global:exercise_chest').digest()[:8].hex())
def simulate(ixs,label):
    bh=Hash.from_string(rpc('getLatestBlockhash',[])['result']['value']['blockhash'])
    msg=Message.new_with_blockhash(ixs,FEE_PAYER,bh)
    tx=Transaction.populate(msg,[Signature.default()]*msg.header.num_required_signatures)
    raw=base64.b64encode(bytes(tx)).decode()
    out=rpc('simulateTransaction',[raw,{"encoding":"base64","sigVerify":False,"replaceRecentBlockhash":True}])
    v=out['result']['value']
    print('===',label)
    print('err:',v['err'],'units:',v.get('unitsConsumed'))
    for l in v.get('logs',[]):
        if 'Program log' in l or 'failed' in l: print(' ',l)
    print('postTokenBalances:',json.dumps(v.get('postTokenBalances'),indent=1)[:2500])
    return {'label':label,'result':out}
if __name__=='__main__':
    # fix fund disc
    fd=hashlib.sha256(b'global:fund_chest').digest()[:8]
    AUTH=P('2HCafVrE1G6HYg3DcBnHgQ6nVjxVv3RaVE57U5cb1HnW')
    tests=[
      ('4W1AY market4 USDC', '4W1AYNnc3w6uuA74Q2uAfXsMigg2SQMRSkZMxUnUTZ2i','JCtWaweko2yjr21QWtaDuP6HxySDYgg8MwYhgTC9s1hk','46WZrsJ2ofrhQieRmxDyKN1h9uc9BFUTScpmD2NekMPQ','EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v'),
      ('EXJEr market1 mSOL', 'EXJErLXw1DxzcLKf11m98CfK3GB8UBgcsG2qaWB67smy','H4aScmHvRmKEy3WhZntYE2SgikntoWTZyDq6TzbqgzX7','HMxCCyETQGQcjZBh3nbDsWXwGQnUgUjpi2uVt3iWsvyb','mSoLzYCxHdYgdzU16g5QSh3i5K3z3KZK7ytfqcJm7So'),
    ]
    out=[]
    for label,chest,mint,vault,prem_mint in tests:
        chest=P(chest); mint=P(mint); vault=P(vault); pm=P(prem_mint)
        ata1,ix1=create_ata_ix(FEE_PAYER,AUTH,pm)
        ata2,ix2=create_ata_ix(FEE_PAYER,AUTH,mint)
        ix=fund_ix(chest,mint,vault,AUTH,ata1,ata2,1)
        ix=Instruction(PROG,fd+struct.pack('<Q',1),ix.accounts)
        out.append(simulate([ix1,ix2,ix],label+' contracts=1 AUTH=2HCaf'))
        # also large amount
        ix=Instruction(PROG,fd+struct.pack('<Q',400000000000),ix.accounts)
        out.append(simulate([ix1,ix2,ix],label+' contracts=400000000000 AUTH=2HCaf'))
    open('execution-campaign/reports/EX-108-chest-finance-cross-market-exercise/evidence/sim_fund_test.json','w').write(json.dumps(out,indent=1))
