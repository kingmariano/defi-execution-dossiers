#!/usr/bin/env python3
"""Fresh read-only Base state: oracle config/underlying feed, recent intents."""
import json, os, urllib.request
from eth_abi import encode, decode
from eth_utils import keccak

OUT=os.path.dirname(os.path.abspath(__file__))
RPC="https://base-rpc.publicnode.com"
MKT="0xcC3f04C5AF8dFa03a829C5648d05AC3713A7c9b8"
ORACLE="0x8fFa842026874259b47603fcB2394Dccb530A25C"
OPT="0x4BB4C3CDc7562f08e9910A0C7D8bB7e108861eB4"
USDC="0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"

def rpc(method, params):
    req=urllib.request.Request(RPC,data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),headers={"Content-Type":"application/json"})
    with urllib.request.urlopen(req,timeout=60) as r: return json.loads(r.read().decode())

def ethcall(to,data,blk):
    return rpc("eth_call",[{"to":to,"data":data},blk])

def main():
    raw={}
    blk=rpc("eth_blockNumber",[])["result"]
    hdr=rpc("eth_getBlockByNumber",[blk,False])["result"]
    pin=int(blk,16)
    raw["pin"]={"block":pin,"header":hdr}
    print("pin",pin,"ts",int(hdr["timestamp"],16),"baseFee",int(hdr.get("baseFeePerGas","0x0"),16))
    def call(name,to,sig,types=None,args=None,outs=None):
        data="0x"+keccak(text=sig)[:4].hex()
        if types: data+=encode(types,args).hex()
        res=ethcall(to,data,blk)
        raw[name]={"call":sig,"to":to,"raw_response":res}
        if "result" in res and outs:
            try:
                raw[name]["decoded"]=decode(outs,bytes.fromhex(res["result"][2:]))
            except Exception as e: raw[name]["decode_error"]=str(e)
        elif "result" in res:
            raw[name]["decoded"]=res["result"]
        return raw[name].get("decoded")
    print("oracle.maxPriceAge", call("oracle.maxPriceAge",ORACLE,"maxPriceAge()",outs=["uint256"]))
    print("oracle.maxSpotAge", call("oracle.maxSpotAge",ORACLE,"maxSpotAge()",outs=["uint256"]))
    print("oracle.requiredSigners?", raw.get("oracle.maxPriceAge"))
    # underlyings(address) returns (feed,feedDecimals,spotMaxAge,symbol?) - inspect via ABI later
    # use ViewMod ABI from /tmp
    abi=json.loads(json.load(open('/tmp/ViewMod_source.json'))['ABI'])
    fns={i['name']:i for i in abi if i.get('type')=='function'}
    # underlyings output
    item=fns.get('underlyings')
    print('underlyings ABI', item and [(o['name'],o['type']) for o in item['outputs']])
    if item:
        types=item['inputs'][0]['type']
        outs=[o['type'] for o in item['outputs']]
        data="0x"+keccak(text="underlyings(address)")[:4].hex()+encode(['address'],[OPT]).hex()
        res=ethcall(MKT,data,blk); raw['market.underlyings']={'raw':res}
        try:
            vals=decode(outs,bytes.fromhex(res['result'][2:]))
            d={o['name']:vals[i] for i,o in enumerate(item['outputs'])}
            raw['market.underlyings']['decoded']=d
            print('underlyings',d)
            feed=d.get('feed')
            if feed and feed!='0x0000000000000000000000000000000000000000':
                sig="latestRoundData()"
                res2=ethcall(feed,"0x"+keccak(text=sig)[:4].hex(),blk)
                raw['chainlink.latestRoundData']={'feed':feed,'raw':res2}
                try:
                    vals=decode(['uint80','int256','uint256','uint256','uint80'],bytes.fromhex(res2['result'][2:]))
                    raw['chainlink.latestRoundData']['decoded']={'roundId':str(vals[0]),'answer':str(vals[1]),'startedAt':str(vals[2]),'updatedAt':str(vals[3]),'answeredInRound':str(vals[4])}
                    print('chainlink',raw['chainlink.latestRoundData']['decoded'], 'age', int(hdr['timestamp'],16)-vals[3])
                except Exception as e: print('chainlink decode err',e)
        except Exception as e: print('underlying decode err',e)
    # intents 400..nextIntentId-1 from marketConfig
    mc=call('marketConfig',MKT,'marketConfig()',outs=[fns['marketConfig']['outputs'][0]['type']])
    nextid=None
    try:
        # decode tuple via components
        comps=fns['marketConfig']['outputs'][0]['components']
        vals=decode([fns['marketConfig']['outputs'][0]['type']],bytes.fromhex(raw['marketConfig']['raw_response']['result'][2:]))[0]
        cfg={comps[i]['name']:vals[i] for i in range(len(comps))}
        nextid=cfg['nextIntentId']; raw['marketConfig']['decoded']=cfg
        print('nextIntentId',nextid)
    except Exception as e: print('mc decode err',e)
    # intents outputs from ViewMod ABI
    it=next(i for i in abi if i.get('name')=='intents')
    intents=[]
    for i in range(425, (nextid or 445)):
        data="0x"+keccak(text="intents(uint256)")[:4].hex()+encode(['uint256'],[i]).hex()
        res=ethcall(MKT,data,blk)
        try:
            vals=decode([o['type'] for o in it['outputs']],bytes.fromhex(res['result'][2:]))
            d={o['name']:vals[j] for j,o in enumerate(it['outputs'])}
            intents.append({'id':i,**{k:(str(v) if isinstance(v,(int,)) and not isinstance(v,bool) else v) for k,v in d.items()}})
        except Exception as e:
            intents.append({'id':i,'error':str(e),'raw':res})
    raw['intents']=intents
    for x in intents: print('intent',x)
    with open(os.path.join(OUT,'base_activity_raw.json'),'w') as f: json.dump(raw,f,indent=1,default=str)
if __name__=='__main__': main()
