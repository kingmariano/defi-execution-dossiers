#!/usr/bin/env python3
"""Scan every NAVI incentive_v3 pool/rule for the leaked AccountCap owner's unclaimed rewards."""
import base64,json,os,urllib.request
from concurrent.futures import ThreadPoolExecutor
GQL="https://graphql.mainnet.sui.io/graphql"
NAVI="0x62982dad27fb10bb314b3384d5de8d2ac2d72ab2dbeae5d801dbdb9efa816c80"
USER="0x70b4dc08a774a57f7b3f67a66f05fdd6720519e1086f9a846f274a74ff5a28f6"
k=base64.b64encode(bytes.fromhex(USER[2:])).decode()
def gql(q):
    req=urllib.request.Request(GQL,data=json.dumps({"query":q}).encode(),headers={"Content-Type":"application/json"})
    with urllib.request.urlopen(req,timeout=60) as r: d=json.load(r)
    if d.get('errors'): raise RuntimeError(d['errors'])
    return d['data']
def main():
    out={}
    out['checkpoint_before']=gql("{ checkpoint { sequenceNumber digest timestamp } }")['checkpoint']
    inc=gql('{ object(address:"%s") { asMoveObject { contents { json } } } }'%NAVI)['object']['asMoveObject']['contents']['json']
    tasks=[]
    for pool in inc['pools']['contents']:
        for rule in pool['value']['rules']['contents']:
            rv=rule['value']
            for fld in ('user_total_rewards','user_rewards_claimed'):
                tasks.append((pool['key'],rule['key'],rv['option'],rv['reward_coin_type'],rv['enable'],fld,rv[fld]['id']))
    def fetch(t):
        pool,rid,opt,rct,en,fld,tid=t
        q='''{ multiGetDynamicFields(keys:[{parent:"%s", name:{type:"address", bcs:"%s"}}]) { contents { json } } }'''%(tid,k)
        d=gql(q)['multiGetDynamicFields'][0]
        val=d['contents']['json']['value'] if d and d.get('contents') else None
        return (pool,rid,opt,rct,en,fld,val)
    res={}
    with ThreadPoolExecutor(max_workers=8) as ex:
        for pool,rid,opt,rct,en,fld,val in ex.map(fetch,tasks):
            res.setdefault((pool,rid),{'pool':pool,'rule_id':rid,'option':opt,'reward_coin_type':rct,'enable':en})[fld]=val
    rows=sorted(res.values(),key=lambda x:(x['pool'],x['rule_id']))
    nonzero=[]
    for r in rows:
        tr=int(r.get('user_total_rewards') or 0); cl=int(r.get('user_rewards_claimed') or 0)
        r['claimed']=str(cl); r['claimable']=str(max(tr-cl,0))
        if tr!=0 or cl!=0: nonzero.append(r)
    out['total_rules_scanned']=len(rows)
    out['nonzero_rules']=nonzero
    out['all_rules']=rows
    out['checkpoint_after']=gql("{ checkpoint { sequenceNumber digest timestamp } }")['checkpoint']
    json.dump(out,open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'navi_all_rules_scan.json'),'w'),indent=1)
    print('checkpoint',out['checkpoint_before'],'->',out['checkpoint_after'])
    print('rules scanned',len(rows),'nonzero',len(nonzero))
    for r in nonzero: print(r)
if __name__=='__main__': main()
