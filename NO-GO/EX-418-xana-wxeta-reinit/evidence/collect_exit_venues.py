#!/usr/bin/env python3
"""Read-only enumeration of WXETA exit venues on Ethereum at the pinned block.
Usage: ETH_RPC=<ethereum rpc> python3 collect_exit_venues.py
No transaction is signed or broadcast."""
import json, os, subprocess, urllib.request
RPC=os.environ.get("ETH_RPC","https://ethereum-rpc.publicnode.com")
OUT=os.path.dirname(os.path.abspath(__file__))
PIN=26746693
WXETA="0xf9670d8720b8b2150c380452328a53D243A3cbf2"
TOKENS={
 "WETH":"0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2",
 "USDT":"0xdAC17F958D2ee523a2206206994597C13D831ec7",
 "USDC":"0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48",
 "DAI":"0x6B175474E89094C44Da98b954EedeAC495271d0F",
 "WBTC":"0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599",
}
V2_FACTORIES={
 "uniswap_v2":"0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f",
 "sushiswap_v2":"0xC0AEe478e3658e2610c5F7A4A2E1777cE9e4f2Ac",
 "shibaswap_v2":"0x115934131916C8b277DD010Ee02de363c09d037c",
}
V3_FACTORY="0x1F98431c8aD98523631AE4a59f267346ea31F984"
def cast_call(to,sig,args,block=hex(PIN)):
    out=subprocess.check_output(["cast","call",to,sig,*map(str,args),"--block",str(PIN),"--rpc-url",RPC],text=True).strip()
    return out
def cast_calldata_dec(data):
    return data
out={"pinned_block":PIN,"wxeta":WXETA,"v2_pairs":{},"v3_pools":{}}
for fname,faddr in V2_FACTORIES.items():
    for sym,tok in TOKENS.items():
        try:
            pair=cast_call(faddr,"getPair(address,address)(address)",[WXETA,tok]).split()[0]
        except Exception as e:
            pair="ERROR:"+str(e)[:80]
        if pair.lower()!="0x0000000000000000000000000000000000000000":
            out["v2_pairs"][f"{fname}:{sym}"]={"factory":faddr,"pair":pair}
for fee in [100,500,3000,10000]:
    for sym,tok in TOKENS.items():
        try:
            pool=cast_call(V3_FACTORY,"getPool(address,address,uint24)(address)",[WXETA,tok,fee]).split()[0]
        except Exception as e:
            pool="ERROR:"+str(e)[:80]
        if pool.lower()!="0x0000000000000000000000000000000000000000":
            out["v3_pools"][f"uni_v3:{sym}:{fee}"]={"pool":pool,"fee":fee}
# Confirm pair state at pin
r=subprocess.check_output(["cast","call","0x36f650cE22C00308c0DE01915a7d86e8EB2ACFCf","getReserves()(uint112,uint112,uint32)","--block",str(PIN),"--rpc-url",RPC],text=True).strip()
out["official_pair_reserves"]=r
out["official_pair_usdt_balance"]=subprocess.check_output(["cast","call","0xdAC17F958D2ee523a2206206994597C13D831ec7","balanceOf(address)(uint256)","0x36f650cE22C00308c0DE01915a7d86e8EB2ACFCf","--block",str(PIN),"--rpc-url",RPC],text=True).strip()
out["official_pair_wxeta_balance"]=subprocess.check_output(["cast","call",WXETA,"balanceOf(address)(uint256)","0x36f650cE22C00308c0DE01915a7d86e8EB2ACFCf","--block",str(PIN),"--rpc-url",RPC],text=True).strip()
with open(os.path.join(OUT,"exit_venues_onchain.json"),"w") as f: json.dump(out,f,indent=1)
print(json.dumps(out,indent=1))
