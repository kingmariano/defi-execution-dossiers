#!/usr/bin/env python3
"""Fresh live-state collector for EX-422 (Fortress sFUSD, Avalanche C-Chain).
Read-only JSON-RPC calls pinned at PIN_BLOCK; writes raw request/response JSON."""
import json, os, hashlib, requests
from Crypto.Hash import keccak
from eth_abi import encode, decode

RPC="https://api.avax.network/ext/bc/C/rpc"
PIN=104491104
OUT=os.path.dirname(os.path.abspath(__file__))

def sel(sig):
    k=keccak.new(digest_bits=256); k.update(sig.encode()); return "0x"+k.hexdigest()[:8]
def enc(sig,types,args): return sel(sig)+encode(types,args).hex()
raw_log=[]
def rpc(label,method,params):
    payload={"jsonrpc":"2.0","id":len(raw_log)+1,"method":method,"params":params}
    r=requests.post(RPC,json=payload,timeout=30)
    try: resp=r.json()
    except Exception: resp={"_http_status":r.status_code,"_text":r.text[:2000]}
    raw_log.append({"label":label,"request":payload,"response":resp,"http_status":r.status_code})
    return resp
def call(label,to,data,block=PIN): return rpc(label,"eth_call",[{"to":to,"data":data},hex(block)])
def write(n,o): open(os.path.join(OUT,n),"w").write(json.dumps(o,indent=1))

sFUSD="0x85a0A3A7A475A76c7116B30e85Af01E58a20f41D"
FUSD="0xc6636e205460bE6073b65094422910161d767ef2"
USDCe="0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664"
wsFUSD="0x1cBf6A83ef858a0B4b619f72ff7D8585dB6Be701"
FORT="0xf6d46849DB378AE01D93732585BEc2C4480D1fD5"
sFORT="0x6B8FB769d1957F2c29aBc9d1bEB95851cce775D8"
STAKING="0x4D8ba74820e2d6EaD2Ea154586CB7dfbA8A691aa"
TREASURY="0xb8e8D2E97C5F4594F65CCe0f5888C641C7A3a056"
wsFORT="0xF3823A2504b5C5907fDd0f708efa0198bE4D837C"
LP1="0x3E5F198B46F3dE52761b02d4aC8ef4cECeAc22D6"
WAVAX="0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7"
MIM="0x130966628846BFd36ff31a822705796e8cb8C18D"
ROUTER="0x60aE616a2155Ee3d9A68541Ba4544862310933d4"
FACTORY="0x9ad6c38be94206ca50bb0d90783181662f0cfa10"
OWNER="0x57E04786E231Af3343562C062E0d058F25daCE9E"
MIMFUSD="0xc24cda5Fcde3e76f7195B7519a8E36f061c123a3"
FORTFUSD="0x4829f7595597eb88fd06e53a882bb6de7c546033"
ATT="0x000000000000000000000000000000000000bEEF"

blk=rpc("pin_block_header","eth_getBlockByNumber",[hex(PIN),False]); write("pin_block_raw.json",blk)
chain=rpc("chain_id","eth_chainId",[]); gp=rpc("gas_price","eth_gasPrice",[])
write("gas_fresh.json",{"pin_block":PIN,"eth_chainId":chain,"eth_gasPrice":gp,"pin_header":blk.get("result")})

# codes
addrs={"sFUSD":sFUSD,"FUSD":FUSD,"USDCe":USDCe,"wsFUSD":wsFUSD,"FORT":FORT,"sFORT":sFORT,"STAKING":STAKING,"TREASURY":TREASURY,"wsFORT":wsFORT,"LP1":LP1,"ROUTER":ROUTER,"FACTORY":FACTORY,"MIMFUSD":MIMFUSD,"FORTFUSD":FORTFUSD}
codes={}
for n,a in addrs.items():
    resp=rpc("getCode_"+n,"eth_getCode",[a,hex(PIN)])
    code=resp.get("result","0x"); b=bytes.fromhex(code[2:]) if code.startswith("0x") else b""
    codes[n]={"address":a,"code_bytes":len(b),"keccak256":"0x"+keccak.new(digest_bits=256,data=b).hexdigest(),"sha256":hashlib.sha256(b).hexdigest()}
write("code_hashes_fresh.json",codes)

# state reads
calls=[]
def add(label,to,sig,types=None,args=None):
    data=sel(sig) if types is None else enc(sig,types,args); calls.append((label,to,data))

add("sFUSD.owner",sFUSD,"owner()")
add("sFUSD.claimDelay",sFUSD,"claimDelay()")
add("sFUSD.redemptionFee",sFUSD,"redemptionFee()")
add("sFUSD.totalSupply",sFUSD,"totalSupply()")
add("sFUSD.balanceOf(ATT)",sFUSD,"balanceOf(address)",["address"],[ATT])
add("sFUSD.claimTimestamps(ATT)",sFUSD,"claimTimestamps(address)",["address"],[ATT])
add("sFUSD.claims(ATT,USDCe)",sFUSD,"claims(address,address)",["address","address"],[ATT,USDCe])
add("USDCe.balanceOf(sFUSD)",USDCe,"balanceOf(address)",["address"],[sFUSD])
add("USDCe.balanceOf(TREASURY)",USDCe,"balanceOf(address)",["address"],[TREASURY])
add("USDCe.balanceOf(wsFUSD)",USDCe,"balanceOf(address)",["address"],[wsFUSD])
add("USDCe.balanceOf(LP1)",USDCe,"balanceOf(address)",["address"],[LP1])
add("USDCe.decimals",USDCe,"decimals()")
add("USDCe.symbol",USDCe,"symbol()")
add("FUSD.balanceOf(sFUSD)",FUSD,"balanceOf(address)",["address"],[sFUSD])
add("FUSD.balanceOf(ATT)",FUSD,"balanceOf(address)",["address"],[ATT])
add("FUSD.totalSupply",FUSD,"totalSupply()")
add("FUSD.decimals",FUSD,"decimals()")
add("FUSD.owner",FUSD,"owner()")
add("wsFUSD.totalSupply",wsFUSD,"totalSupply()")
add("wsFUSD.balanceOf(sFUSD)",wsFUSD,"balanceOf(address)",["address"],[sFUSD])
add("Treasury.sFUSD_bal",sFUSD,"balanceOf(address)",["address"],[TREASURY])
add("Treasury.LP1_bal",LP1,"balanceOf(address)",["address"],[TREASURY])
add("Treasury.WAVAX_bal",WAVAX,"balanceOf(address)",["address"],[TREASURY])
add("Treasury.totalReserves",TREASURY,"totalReserves()")
add("Treasury.totalDebt",TREASURY,"totalDebt()")
add("Staking.FORT_bal",FORT,"balanceOf(address)",["address"],[STAKING])
add("sFORT.totalSupply",sFORT,"totalSupply()")
add("sFORT.circulatingSupply",sFORT,"circulatingSupply()")
add("sFORT.balanceOf(wsFORT)",sFORT,"balanceOf(address)",["address"],[wsFORT])
add("LP1.getReserves",LP1,"getReserves()")
add("LP1.totalSupply",LP1,"totalSupply()")
add("MIMFUSD.getReserves",MIMFUSD,"getReserves()")
add("FORTFUSD.getReserves",FORTFUSD,"getReserves()")
add("Factory.getPair(FUSD,WAVAX)",FACTORY,"getPair(address,address)",["address","address"],[FUSD,WAVAX])
add("Factory.getPair(FUSD,MIM)",FACTORY,"getPair(address,address)",["address","address"],[FUSD,MIM])
add("Factory.getPair(FUSD,USDCe)",FACTORY,"getPair(address,address)",["address","address"],[FUSD,USDCe])
add("Factory.getPair(FUSD,FORT)",FACTORY,"getPair(address,address)",["address","address"],[FUSD,FORT])
add("Factory.getPair(WAVAX,MIM)",FACTORY,"getPair(address,address)",["address","address"],[WAVAX,MIM])

reads=[]
for label,to,data in calls:
    resp=call(label,to,data)
    reads.append({"label":label,"to":to,"data":data,"response":resp})
write("state_reads_raw.json",reads)

def res_hex(label):
    for x in reads:
        if x["label"]==label: return x["response"].get("result")
    return None
def as_int(h):
    if not h or h=="0x": return None
    return int(h,16)
def as_addr(h):
    if not h or h=="0x": return None
    return "0x"+h[-40:]

# Router quotes: 1.3e12 wei (dossier probe) and minimal input for full 101,194 USDC.e claim
path=[WAVAX,MIM,FUSD]
q1=call("Router.getAmountsOut(1.3e12)",ROUTER,enc("getAmountsOut(uint256,address[])",["uint256","address[]"],[1300000000000,path]))
reads.append({"label":"Router.getAmountsOut(1.3e12)","to":ROUTER,"response":q1})
# min burn value for 101,194 raw USDC.e claim: claim=floor(value*9990*1e6/1e22)
min_val=(101194*10**22 + 9990*10**6 - 1)//(9990*10**6)
# adjust to ensure floor >=101194
while min_val*9990*10**6//10**22 < 101194: min_val+=1
qin=call("Router.getAmountsIn(min_burn_value)",ROUTER,enc("getAmountsIn(uint256,address[])",["uint256","address[]"],[min_val,path]))
reads.append({"label":"Router.getAmountsIn(min_burn_value)","to":ROUTER,"response":qin})
write("router_quotes_fresh.json",{
 "pin_block":PIN,"path":path,"quote_1.3e12_avax_wei":q1,"min_burn_value_raw_fusd":min_val,
 "claim_from_min_burn":min_val*9990*10**6//10**22,"quote_min_avax_wei":qin,
 "dossier_quote_1.3e12":106719993652290979,"dossier_min_burn_value":101290000000000000
})

# Aave/Balancer/others presence + balances
providers={
 "AaveV3Pool":"0x794a61358D6845594F94dc1DB02A252b5b4814aD",
 "AaveV3AddressesProvider":"0xa97684ead0e402dC232d5A977953DF7ECBaB3CDb",
 "BalancerV2Vault":"0xBA12222222228d8Ba445958a75a0704d566BF2C8",
 "MorphoBlue":"0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb",
 "EulerEVault":"0x27182842E098f60e3D576794A5bFFb0777E025d3",
 "TraderJoeFactory":"0x9ad6c38be94206ca50bb0d90783181662f0cfa10",
 "UniswapV3Factory":"0x1F98431c8aD98523631AE4a59f267346ea31F984"
}
fl={}
for n,a in providers.items():
    c=rpc("getCode_fl_"+n,"eth_getCode",[a,hex(PIN)])
    code=c.get("result","0x")
    entry={"address":a,"code_bytes":(len(code)-2)//2 if code.startswith("0x") else 0}
    if entry["code_bytes"]>0 and n in ("AaveV3Pool","BalancerV2Vault"):
        # WAVAX and USDCe balances held by provider
        entry["WAVAX_balance_raw"]=as_int(call("fl_bal_WAVAX_"+n,WAVAX,enc("balanceOf(address)",["address"],[a])).get("result"))
        entry["USDCe_balance_raw"]=as_int(call("fl_bal_USDCe_"+n,USDCe,enc("balanceOf(address)",["address"],[a])).get("result"))
    if n=="AaveV3Pool" and entry["code_bytes"]>0:
        prem=call("Aave_FLASHLOAN_PREMIUM_TOTAL",a,sel("FLASHLOAN_PREMIUM_TOTAL()"))
        entry["FLASHLOAN_PREMIUM_TOTAL_raw"]=as_int(prem.get("result"))
        rd=call("Aave_getReserveData_WAVAX",a,enc("getReserveData(address)",["address"],[WAVAX]))
        entry["getReserveData_WAVAX_raw"]=rd.get("result")
        rd2=call("Aave_getReserveData_USDCe",a,enc("getReserveData(address)",["address"],[USDCe]))
        entry["getReserveData_USDCe_raw"]=rd2.get("result")
    if n=="BalancerV2Vault" and entry["code_bytes"]>0:
        # fee collector not needed; try getProtocolFeesCollector
        pfc=call("Balancer_getProtocolFeesCollector",a,sel("getProtocolFeesCollector()"))
        pfc_addr=as_addr(pfc.get("result"))
        entry["protocolFeesCollector"]=pfc_addr
        if pfc_addr:
            flp=call("Balancer_getFlashLoanFeePercentage",pfc_addr,sel("getFlashLoanFeePercentage()"))
            entry["flashLoanFeePercentage_raw"]=as_int(flp.get("result"))
    fl[n]=entry
write("flashloan_providers_fresh.json",fl)

# prices
px=requests.get("https://coins.llama.fi/prices/current/coingecko:ethereum,coingecko:avalanche-2,coingecko:usd-coin,coingecko:magic-internet-money",timeout=30)
write("prices_fresh.json",{"url":"https://coins.llama.fi/prices/current/coingecko:ethereum,coingecko:avalanche-2,coingecko:usd-coin,coingecko:magic-internet-money","response_json":px.json(),"http_status":px.status_code})

# decode summary for swap math
gr_mimfusd=decode(["uint112","uint112","uint32"],bytes.fromhex(res_hex("MIMFUSD.getReserves")[2:]))
gr_fortfusd=decode(["uint112","uint112","uint32"],bytes.fromhex(res_hex("FORTFUSD.getReserves")[2:]))
q1_arr=decode(["uint256[]"],bytes.fromhex(q1["result"][2:]))[0]
qin_arr=decode(["uint256[]"],bytes.fromhex(qin["result"][2:]))[0]
summary={
 "pin_block":PIN,
 "sFUSD_usdce_raw":as_int(res_hex("USDCe.balanceOf(sFUSD)")),
 "sFUSD_owner":as_addr(res_hex("sFUSD.owner")),
 "sFUSD_claimDelay":as_int(res_hex("sFUSD.claimDelay")),
 "sFUSD_redemptionFee":as_int(res_hex("sFUSD.redemptionFee")),
 "sFUSD_totalSupply":as_int(res_hex("sFUSD.totalSupply")),
 "min_burn_value_raw_fusd":min_val,
 "claim_from_min_burn_raw_usdce":min_val*9990*10**6//10**22,
 "quote_1.3e12_avax_wei_to_fusd":q1_arr[-1],
 "quote_min_avax_wei_in":qin_arr[0],
 "quote_min_mim_out":qin_arr[1],
 "quote_min_fusd_out":qin_arr[2],
 "MIMFUSD_reserves":[gr_mimfusd[0],gr_mimfusd[1]],
 "FORTFUSD_reserves":[gr_fortfusd[0],gr_fortfusd[1]],
 "WAVAX_MIM_pair":as_addr(res_hex("Factory.getPair(WAVAX,MIM)")),
 "FUSD_WAVAX_pair":as_addr(res_hex("Factory.getPair(FUSD,WAVAX)")),
 "FUSD_USDCe_pair":as_addr(res_hex("Factory.getPair(FUSD,USDCe)")),
 "FUSD_FORT_pair":as_addr(res_hex("Factory.getPair(FUSD,FORT)")),
}
write("decoded_summary.json",summary)
write("all_rpc_raw.json",raw_log)
print(json.dumps(summary,indent=1))
