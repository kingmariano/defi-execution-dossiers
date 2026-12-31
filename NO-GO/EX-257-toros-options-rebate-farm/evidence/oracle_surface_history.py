#!/usr/bin/env python3
"""Read recent Toros oracle SurfaceUpdated/SignedSpotUpdated logs to establish cadence and freshness window."""
import json,os,urllib.request,datetime
OUT=os.path.dirname(os.path.abspath(__file__))
RPC="https://base-rpc.publicnode.com"
ORACLE="0x8fFa842026874259b47603fcB2394Dccb530A25C"
SURF="0xa615ed2f41ec2940f47f32241225e0a7ab937f33ccba4e9095dfa5394423b11c"
SPOT="0x8e2b381489a2edb91539dcc0f076f903b06a6f9d81041af5fef15394404bc85f"
def rpc(m,p):
    req=urllib.request.Request(RPC,data=json.dumps({"jsonrpc":"2.0","id":1,"method":m,"params":p}).encode(),headers={"Content-Type":"application/json"})
    with urllib.request.urlopen(req,timeout=60) as r: return json.loads(r.read().decode())
from eth_abi import decode
def main():
    latest=int(rpc("eth_blockNumber",[])["result"],16)
    lh=rpc("eth_getBlockByNumber",[hex(latest),False])["result"]
    raw={"latest_block":latest,"latest_ts":int(lh["timestamp"],16),"surface":[],"spot":[]}
    for start in range(latest-500000,latest+1,50000):
        end=min(start+49999,latest)
        for key,topic in (("surface",SURF),("spot",SPOT)):
            r=rpc("eth_getLogs",[{"address":ORACLE,"topics":[topic],"fromBlock":hex(start),"toBlock":hex(end)}])
            if "error" in r: print("err",r["error"]); continue
            for l in r["result"]:
                bn=int(l["blockNumber"],16)
                h=rpc("eth_getBlockByNumber",[hex(bn),False])["result"]
                ts=int(h["timestamp"],16)
                if key=="surface":
                    vals=decode(["uint256","uint256","int256","uint256","uint64"],bytes.fromhex(l["data"][2:]))
                    raw[key].append({"block":bn,"block_ts":ts,"block_ts_iso":datetime.datetime.fromtimestamp(ts,datetime.UTC).isoformat(),"optionAsset":l["topics"][1],"expiry":int(l["topics"][2],16),"feed_ts":vals[4],"tx":l["transactionHash"]})
                else:
                    vals=decode(["uint256","uint64"],bytes.fromhex(l["data"][2:]))
                    raw[key].append({"block":bn,"block_ts":ts,"block_ts_iso":datetime.datetime.fromtimestamp(ts,datetime.UTC).isoformat(),"asset":l["topics"][1],"price":str(vals[0]),"feed_ts":vals[1],"tx":l["transactionHash"]})
    # ETH option asset surface cadence
    eth="0x0000000000000000000000004bb4c3cdc7562f08e9910a0c7d8bb7e108861eb4"
    eths=[x for x in raw["surface"] if x["optionAsset"].lower()==eth]
    raw["eth_surface"]=eths
    if len(eths)>=2:
        deltas=[eths[i+1]["block_ts"]-eths[i]["block_ts"] for i in range(len(eths)-1)]
        raw["eth_surface_deltas_s"]=deltas
        raw["eth_surface_blocks_deltas"]=[eths[i+1]["block"]-eths[i]["block"] for i in range(len(eths)-1)]
        raw["eth_last_surface_age_s_at_latest"]=raw["latest_ts"]-eths[-1]["feed_ts"]
        raw["eth_next_projected_utc"]=datetime.datetime.fromtimestamp(eths[-1]["block_ts"]+sum(deltas)/len(deltas),datetime.UTC).isoformat()
    json.dump(raw,open(os.path.join(OUT,"oracle_surface_history.json"),"w"),indent=1)
    print("latest",latest,datetime.datetime.fromtimestamp(raw["latest_ts"],datetime.UTC).isoformat())
    print("surface logs",len(raw["surface"]),"eth surface",len(eths))
    print("last eth surface",eths[-1] if eths else None)
    print("deltas s",raw.get("eth_surface_deltas_s"))
    print("last age",raw.get("eth_last_surface_age_s_at_latest"),"next projected",raw.get("eth_next_projected_utc"))
    print("spot logs",len(raw["spot"]),"last spot",raw["spot"][-1] if raw["spot"] else None)
if __name__=="__main__": main()
