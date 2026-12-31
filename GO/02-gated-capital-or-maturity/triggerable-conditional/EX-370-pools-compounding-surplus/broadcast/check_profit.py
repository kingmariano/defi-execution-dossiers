#!/usr/bin/env python3
"""Live preflight for EX-370 tokenId 505052 claim profit. Read-only; no keys.
Computes current claim value minus 1e20 liquidity cost in ETH at pool spot, USD, and net after bridge/gas buffer.
Aborts (exit 1) if net after bridge < --min-profit-usd.
"""
import argparse, json, sys, urllib.request
from decimal import Decimal, getcontext
getcontext().prec=60
PM='0x58daec3116aae6D93017bAAea7749052E8a04fA7'
STATEVIEW='0xF3334192D15450CdD385c8B70e03f9A6bD9E673b'
RECIPIENT='0xF9526dd3361fe0ba6b7a99533ed471d3e808e99a'
TOKEN_ID=505052
def sel(sig):
    from hashlib import sha3_256
    # keccak via pure python? use eth_hash? fallback to known selectors
    return None
# Known 4-byte selectors (keccak256)
SEL_AMOUNTS='0x45f0a44f'      # amounts(uint256)
SEL_POS='0x7ba03aad'          # getPoolAndPositionInfo(uint256)
SEL_SLOT0='0xc815641c'        # getSlot0(bytes32)
def rpc(url, method, params):
    body=json.dumps({'jsonrpc':'2.0','id':1,'method':method,'params':params}).encode()
    req=urllib.request.Request(url,data=body,headers={'Content-Type':'application/json','User-Agent':'Mozilla/5.0'})
    with urllib.request.urlopen(req,timeout=30) as r: return json.load(r)
def call(url,to,data):
    r=rpc(url,'eth_call',[{'to':to,'data':data},'latest'])
    if 'error' in r: raise RuntimeError(str(r['error']))
    return r['result']
def sign24(x):
    x &= 0xffffff
    return x-0x1000000 if x & 0x800000 else x
def keccak256_hex(data:bytes):
    # lazy import; python environment has pycryptodome (used by evidence scripts)
    from Crypto.Hash import keccak
    k=keccak.new(digest_bits=256); k.update(data); return '0x'+k.hexdigest()
def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--rpc-url', default=None)
    ap.add_argument('--min-profit-usd', type=float, default=5.5)
    ap.add_argument('--eth-usd', type=float, default=1568.76617215)
    ap.add_argument('--bridge-buffer', type=float, default=0.85)
    a=ap.parse_args()
    url=a.rpc_url or __import__('os').environ.get('RPC_URL')
    if not url: print('ABORT: RPC_URL missing'); sys.exit(2)
    bn=int(rpc(url,'eth_blockNumber',[])['result'],16)
    arg='%064x'%TOKEN_ID
    ra=call(url,RECIPIENT,SEL_AMOUNTS+arg)
    c0=int(ra[2:66],16); c1=int(ra[66:130],16)
    info=call(url,PM,SEL_POS+arg)
    b=bytes.fromhex(info[2:]); words=[int.from_bytes(b[i*32:(i+1)*32],'big') for i in range(len(b)//32)]
    c0addr='0x'+words[0].to_bytes(32,'big')[-20:].hex(); c1addr='0x'+words[1].to_bytes(32,'big')[-20:].hex()
    fee=words[2]; ts=words[3] if words[3]<2**31 else words[3]-2**32; hooks='0x'+words[4].to_bytes(32,'big')[-20:].hex()
    pinfo=words[5]; tl=sign24((pinfo>>8)&0xffffff); tu=sign24((pinfo>>32)&0xffffff)
    keybytes=b''.join([int(c0addr,16).to_bytes(32,'big'),int(c1addr,16).to_bytes(32,'big'),fee.to_bytes(32,'big'),(ts if ts>=0 else (1<<256)+ts).to_bytes(32,'big'),int(hooks,16).to_bytes(32,'big')])
    pid=keccak256_hex(keybytes)
    slot0=call(url,STATEVIEW,SEL_SLOT0+pid[2:])
    sqrtPx=int(slot0[2:66],16); tick=int(slot0[66:130],16)
    sqrtP=Decimal(sqrtPx)/Decimal(2)**96; sq=sqrtP*sqrtP
    sqrtA=Decimal('1.0001')**(Decimal(tl)/2); sqrtB=Decimal('1.0001')**(Decimal(tu)/2)
    L=Decimal(10)**20
    if sqrtP<=sqrtA:
        amt0=L*(1/sqrtA-1/sqrtB); amt1=Decimal(0)
    elif sqrtP>=sqrtB:
        amt0=Decimal(0); amt1=L*(sqrtB-sqrtA)
    else:
        amt0=L*(1/sqrtP-1/sqrtB); amt1=L*(sqrtP-sqrtA)
    cost_eth=(amt0+amt1/sq)/Decimal(1e18)
    claim_eth=(Decimal(c0)+Decimal(c1)/sq)/Decimal(1e18)
    net_eth=claim_eth-cost_eth
    net_usd=float(net_eth)*a.eth_usd
    net_after=net_usd-a.bridge_buffer
    print(json.dumps({'block':bn,'tokenId':TOKEN_ID,'attributed_c0_wei':str(c0),'attributed_c1_raw':str(c1),'sqrtPriceX96':str(sqrtPx),'tick':tick,'tickLower':tl,'tickUpper':tu,'claim_eth':float(claim_eth),'liquidity_floor_cost_eth':float(cost_eth),'net_eth_before_bridge':float(net_eth),'net_usd_before_bridge':round(net_usd,4),'net_usd_after_bridge_buffer':round(net_after,4),'min_profit_usd_required':a.min_profit_usd,'eth_usd':a.eth_usd,'bridge_buffer_usd':a.bridge_buffer},indent=1))
    if net_after < a.min_profit_usd:
        print(f"ABORT: projected claim net after bridge buffer ${net_after:.2f} < required ${a.min_profit_usd:.2f}. Wait for fee accrual/price and re-run; see REPORT §7 maturity projection.", file=sys.stderr)
        sys.exit(1)
    print('PREFLIGHT PASS: expected net after bridge buffer >= minimum; run forge script dry-run before broadcast.')
if __name__=='__main__': main()
