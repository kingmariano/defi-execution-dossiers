#!/usr/bin/env python3
"""Fresh read-only NEAR mainnet reads for EX-154 LazyFi. No signing/broadcast."""
import json, urllib.request, base64, hashlib, os, datetime
OUT=os.path.dirname(os.path.abspath(__file__))
RPC='https://rpc.mainnet.fastnear.com'
APP='app-rewards.lazyfi-wallet.near'
def rpc(method,params,timeout=40):
    req=urllib.request.Request(RPC,data=json.dumps({'jsonrpc':'2.0','id':1,'method':method,'params':params}).encode(),headers={'content-type':'application/json','User-Agent':'Mozilla/5.0'})
    try:
        return json.loads(urllib.request.urlopen(req,timeout=timeout).read())
    except Exception as e:
        return {'error':str(e),'body':getattr(e,'read',lambda:b'')()[:500].decode('utf-8','replace')}
def b58(buf):
    ALPH='123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz'
    x=int.from_bytes(buf,'big'); out=''
    while x>0:
        out=ALPH[x%58]+out; x//=58
    for b in buf:
        if b==0: out='1'+out
        else: break
    return out
def b64(s): return base64.b64encode(json.dumps(s).encode()).decode()
def call_view(method,args):
    r=rpc('query',{'request_type':'call_function','account_id':APP,'method_name':method,'args_base64':b64(args),'finality':'final'})
    res=r.get('result',{}) if isinstance(r,dict) else {}
    val=None
    if 'result' in res:
        try: val=bytes(res['result']).decode('utf-8','replace')
        except Exception: val=res['result']
    return {'method':method,'args':args,'raw':r,'decoded_result':val,'error':res.get('error')}
out={'fetched_at_utc':datetime.datetime.now(datetime.UTC).isoformat().replace('+00:00','Z'),'rpc':RPC,'app':APP}
st=rpc('status',[])
out['status']=st
sync=st.get('result',{}).get('sync_info',{})
out['latest_height']=sync.get('latest_block_height'); out['latest_block_hash']=sync.get('latest_block_hash'); out['latest_block_time']=sync.get('latest_block_time')
blk=rpc('block',{'finality':'final'})
out['block_response']=blk
hdr=blk.get('result',{}).get('header',{})
out['pinned_header']={k:hdr.get(k) for k in ['height','epoch_id','next_epoch_id','hash','prev_hash','timestamp','timestamp_nanosec','gas_price','latest_protocol_version']}
# account, keys, code
out['view_account']=rpc('query',{'request_type':'view_account','account_id':APP,'finality':'final'})
out['view_access_key_list']=rpc('query',{'request_type':'view_access_key_list','account_id':APP,'finality':'final'})
code=rpc('query',{'request_type':'view_code','account_id':APP,'finality':'final'})
code_res=code.get('result',{})
if 'code_base64' in code_res:
    wasm=base64.b64decode(code_res['code_base64'])
    sha=hashlib.sha256(wasm).digest()
    out['view_code_meta']={'block_hash':code_res.get('block_hash'),'block_height':code_res.get('block_height'),'hash':code_res.get('hash'),'wasm_bytes':len(wasm),'sha256_b58':b58(sha),'sha256_hex':sha.hex(),'matches_reported_hash':b58(sha)==code_res.get('hash')}
    # save full code response separately
    json.dump(code,open(os.path.join(OUT,'raw_view_code.json'),'w'))
else:
    out['view_code_error']=code
# sample historical payloads from dossier evidence
sample_path='research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/evidence/sample_txns.json'
samples=json.load(open(sample_path))
hist=[]
for h,row in samples.items():
    for a in row.get('actions',[]):
        if a.get('method')=='get_rewards':
            args_json=a.get('args',{}).get('args_json')
            if args_json:
                hist.append({'tx':h,'data':args_json.get('data'),'signature':args_json.get('signature'),'historical_outcome':row.get('outcomes',{})})
# add known payload from tx_receipts
tr=json.load(open('research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/evidence/tx_receipts.json'))
for a in tr['data'].get('actions',[]):
    if a.get('method_name')=='get_rewards':
        args_json=a.get('args',{}).get('args_json')
        if args_json: hist.append({'tx':'Er1kBMT5tf3nt8PqFec3YFYDaxsqgrwU7eQtJeVyq4Dt','data':args_json.get('data'),'signature':args_json.get('signature'),'historical_outcome':{'status':True}})
# dedupe data
seen=set(); uniq=[]
for h in hist:
    k=(h['data'],tuple(h['signature'] or []))
    if k in seen: continue
    seen.add(k); uniq.append(h)
out['historical_payloads']=uniq
# view calls: valid payload and mutations
if uniq:
    p=uniq[0]
    args={'data':p['data'],'signature':p['signature']}
    out['view_get_rewards_valid_historical']=call_view('get_rewards',args)
    # mutations
    parts=p['data'].split('@')
    muts={}
    muts['mutate_id']=('@'.join(['999999']+parts[1:]))
    muts['mutate_sender']=('@'.join(parts[:3]+['attacker-test.near']+parts[4:]))
    muts['mutate_amount']=('@'.join([parts[0],'1']+parts[2:]))
    muts['mutate_timestamp']=('@'.join(parts[:4]+['1']))
    muts['append_byte']=p['data']+'x'
    out['mutation_tests']={}
    for name,mdata in muts.items():
        out['mutation_tests'][name]=call_view('get_rewards',{'data':mdata,'signature':p['signature']})
out['view_get_owner']=call_view('get_owner',{})
out['view_new_private_check']=call_view('new',{})
# FT balances for 19 tokens from dossier fts list
fts=json.load(open('research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/evidence/fts_app.json'))['data']
ft_out=[]
for t in fts:
    contract=t['contract']; meta=t.get('meta',{})
    args={'account_id':APP}
    r=rpc('query',{'request_type':'call_function','account_id':contract,'method_name':'ft_balance_of','args_base64':b64(args),'finality':'final'})
    val=None; err=None
    res=r.get('result',{}) if isinstance(r,dict) else {}
    if 'result' in res:
        try: val=base64.b64decode(bytes(res['result'])).decode()
        except Exception:
            try: val=bytes(res['result']).decode()
            except Exception: val=str(res['result'])
    if 'error' in res: err=res['error']
    ft_out.append({'contract':contract,'symbol':meta.get('symbol'),'name':meta.get('name'),'decimals':meta.get('decimals'),'dossier_amount':t.get('amount'),'live_balance_raw':val,'error':err,'raw':r})
out['ft_balances']=ft_out
# unique historical sender existence from rewards receipts
rec=json.load(open('research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/evidence/rewards_receipts.json'))['data']
senders=sorted({r.get('predecessor_account_id') for r in rec if r.get('predecessor_account_id')} | {h.get('data','').split('@')[3] for h in uniq})
sender_check=[]
for s in senders:
    r=rpc('query',{'request_type':'view_account','account_id':s,'finality':'final'})
    present='result' in r and 'amount' in r.get('result',{})
    sender_check.append({'account':s,'present':present,'amount_yocto':r.get('result',{}).get('amount') if present else None,'error':r.get('error',{}).get('message') if isinstance(r.get('error'),dict) else r.get('error')})
out['historical_senders']={'count':len(sender_check),'present':sum(1 for x in sender_check if x['present']),'missing':[x for x in sender_check if not x['present']],'all':sender_check}
# market price
try:
    out['market_prices']=json.loads(urllib.request.urlopen('https://coins.llama.fi/prices/current/coingecko:near,coingecko:bitcoin,coingecko:ethereum',timeout=20).read())
except Exception as e: out['market_prices_error']=str(e)
json.dump(out,open(os.path.join(OUT,'live_state.json'),'w'),indent=1)
print('pinned height',out['latest_height'],out['pinned_header'].get('hash'),'wasm',out['view_code_meta'])
print('valid hist view:',out['view_get_rewards_valid_historical']['decoded_result'],out['view_get_rewards_valid_historical']['error'])
print('mutations:',{k:(v['decoded_result'],v['error']) for k,v in out.get('mutation_tests',{}).items()})
print('owner:',out['view_get_owner']['decoded_result'])
print('new:',out['view_new_private_check']['decoded_result'],out['view_new_private_check']['error'])
print('fts:')
for x in ft_out: print(' ',x['contract'][:30],x['symbol'],x['live_balance_raw'],x['error'])
print('senders present',out['historical_senders']['count'],out['historical_senders']['present'],'missing',out['historical_senders']['missing'])
print('market',out.get('market_prices'))
