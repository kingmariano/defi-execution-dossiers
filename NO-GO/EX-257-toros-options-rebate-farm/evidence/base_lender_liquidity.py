#!/usr/bin/env python3
"""Fresh Base lender liquidity + flashloan fee reads at pinned block 77032820."""
import json,os,urllib.request
OUT=os.path.dirname(os.path.abspath(__file__))
RPC="https://base-rpc.publicnode.com"
PIN="0x4975574"  # placeholder replaced below
def rpc(m,p):
    req=urllib.request.Request(RPC,data=json.dumps({"jsonrpc":"2.0","id":1,"method":m,"params":p}).encode(),headers={"Content-Type":"application/json"})
    with urllib.request.urlopen(req,timeout=60) as r: return json.loads(r.read().decode())
from eth_abi import encode,decode
from eth_utils import keccak
def call(to,sig,types=None,args=None):
    data="0x"+keccak(text=sig)[:4].hex()
    if types: data+=encode(types,args).hex()
    return rpc("eth_call",[{"to":to,"data":data},hex(77032820)])
def dec(res,types):
    try: return [str(x) for x in decode(types,bytes.fromhex(res["result"][2:]))]
    except Exception as e: return {"error":str(e),"raw":res}
def main():
    raw={"pin":77032820}
    USDC="0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
    raw["pin_header"]=rpc("eth_getBlockByNumber",[hex(77032820),False])
    # Aave V3
    POOL="0xA238Dd80C259a72e81d7e4664a9801593F98d1c5"
    raw["aave.premium_bps"]={"raw":call(POOL,"FLASHLOAN_PREMIUM_TOTAL()")}
    raw["aave.premium_bps"]["decoded"]=dec(raw["aave.premium_bps"]["raw"],["uint128"])
    rd=call(POOL,"getReserveData(address)",["address"],[USDC])
    raw["aave.reserveData"]={"raw":rd}
    vals=decode(["uint256","uint128","uint128","uint128","uint128","uint128","uint40","uint16","address","address","address","address","uint128","uint128","uint128"],bytes.fromhex(rd["result"][2:]))
    raw["aave.reserveData"]["decoded"]={"aToken":vals[8],"stableDebt":vals[9],"variableDebt":vals[10],"interestRateStrategy":vals[11]}
    raw["aave.aToken_usdc_balance"]={"raw":call(USDC,"balanceOf(address)",["address"],[vals[8]])}
    raw["aave.aToken_usdc_balance"]["decoded"]=dec(raw["aave.aToken_usdc_balance"]["raw"],["uint256"])
    raw["aave.pool_code"]=rpc("eth_getCode",[POOL,hex(77032820)])
    raw["aave.aToken_code"]=rpc("eth_getCode",[vals[8],hex(77032820)])
    # Balancer V2
    VAULT="0xBA12222222228d8Ba445958a75a0704d566BF2C8"
    raw["balancer.vault_usdc_balance"]={"raw":call(USDC,"balanceOf(address)",["address"],[VAULT])}
    raw["balancer.vault_usdc_balance"]["decoded"]=dec(raw["balancer.vault_usdc_balance"]["raw"],["uint256"])
    raw["balancer.fee_collector"]={"raw":call(VAULT,"getProtocolFeesCollector()")}
    fc=decode(["address"],bytes.fromhex(raw["balancer.fee_collector"]["raw"]["result"][2:]))[0]
    raw["balancer.fee_collector"]["decoded"]=fc
    raw["balancer.flash_fee_pct"]={"raw":call(fc,"getFlashLoanFeePercentage()")}
    raw["balancer.flash_fee_pct"]["decoded"]=dec(raw["balancer.flash_fee_pct"]["raw"],["uint256"])
    raw["balancer.vault_code"]=rpc("eth_getCode",[VAULT,hex(77032820)])
    # Morpho Blue
    MB="0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb"
    raw["morpho.morpho_usdc_balance"]={"raw":call(USDC,"balanceOf(address)",["address"],[MB])}
    raw["morpho.morpho_usdc_balance"]["decoded"]=dec(raw["morpho.morpho_usdc_balance"]["raw"],["uint256"])
    raw["morpho.code"]=rpc("eth_getCode",[MB,hex(77032820)])
    # Uniswap V3 USDC/WETH 0.05% pool
    UP="0xd0b53D9277642d899DF5C87A3966A349A798F224"
    raw["uniswap_v3.usdc_balance"]={"raw":call(USDC,"balanceOf(address)",["address"],[UP])}
    raw["uniswap_v3.usdc_balance"]["decoded"]=dec(raw["uniswap_v3.usdc_balance"]["raw"],["uint256"])
    raw["uniswap_v3.pool_code"]=rpc("eth_getCode",[UP,hex(77032820)])
    # compute fees for $500 and $100k
    raw["fee_math"]={
        "aave_500":500000000*5//10000,"aave_100k":100000000000*5//10000,
        "balancer_fee_pct_bps_100":int(raw["balancer.flash_fee_pct"]["decoded"][0]),
        "morpho_fee":"0 (Morpho Blue flashLoan has no fee parameter; repay principal)",
        "uniswap_v3_fee_bps":"5 (0.05% pool fee tier)"
    }
    # keep code hashes truncated
    for k in list(raw):
        if k.endswith('_code') or k.endswith('.pool_code') and isinstance(raw[k],dict):
            raw[k]={"len":len(bytes.fromhex(raw[k]['result'][2:])),"sha256":__import__('hashlib').sha256(bytes.fromhex(raw[k]['result'][2:])).hexdigest()}
        elif k in ('aave.pool_code','aave.aToken_code','balancer.vault_code','morpho.code','uniswap_v3.pool_code'):
            b=bytes.fromhex(raw[k]['result'][2:]); raw[k]={"len":len(b),"sha256":__import__('hashlib').sha256(b).hexdigest()}
    json.dump(raw,open(os.path.join(OUT,'base_lender_liquidity.json'),'w'),indent=1)
    for k in ['aave.premium_bps','aave.aToken_usdc_balance','balancer.vault_usdc_balance','balancer.flash_fee_pct','morpho.morpho_usdc_balance','uniswap_v3.usdc_balance','fee_math']:
        print(k,raw[k].get('decoded',raw[k]))
if __name__=='__main__': main()
