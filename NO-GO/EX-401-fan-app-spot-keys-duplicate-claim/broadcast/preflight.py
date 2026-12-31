#!/usr/bin/env python3
# Preflight for FanAppMaturityExploit. Read-only: no keys, no signing, no broadcast.
# Env: RPC_URL (required, HyperEVM chain 999), MIN_NET_USD (default 5.0),
#      ALLOW_EARLY=1 to bypass maturity timestamp check for diagnostics only,
#      HYPE_USD (default 65.464486035), ETH_USD (default 1548.1270545).
import json, os, sys, time, urllib.request
from collections import defaultdict
RPC=os.environ.get("RPC_URL","").strip()
if not RPC:
    print("ABORT: set RPC_URL to a HyperEVM (chain id 999) RPC endpoint in env", file=sys.stderr); sys.exit(1)
KEYS="0x1ce2521e11d1ff489be872a4091fe423f4e4ea44"
CODE_HASH="fc5cbb91f4ea6230f6701e67725990200adb54657c708ce5241a8b488c6d9a54"
OWNER="0x25b652a90ee7db85a021b25cb4f663d7bc1cdd0e"
MATURITY_TS=1803963379
PLAN=[
 {
  "creator": "0xdc6b533bc1c8046e445b4d5bfc379caa3e2d0438",
  "copies": 1,
  "subscribers": [
   "0x6159fbe050ca486bb0b09406240b13b73e9a4b1e",
   "0xae7e30f77799c65541814ba8af68bc1b605a6962",
   "0xdc6b533bc1c8046e445b4d5bfc379caa3e2d0438",
   "0xfb3001b626fa349ec68b70defedac53de24f9d33",
   "0xfd113e7c1bc7a5424b376842645096287c92fc6a"
  ],
  "expected_day62_decayed": 87,
  "expected_remaining_listed": 0,
  "expected_net_usd": 0.6260941090063967,
  "expected_net_hype": 0.0095638742
 },
 {
  "creator": "0xf9725f5b5e6323c2d466600311bb973f095c8f3a",
  "copies": 116,
  "subscribers": [
   "0x11a677640329663de3d770703c9b9a515995f5b6",
   "0x9d4c20269a6bad594eb4f57cbfecf9d2aed00f00",
   "0xf1e844fae89cd11a1790f016fa7a23bf1eeaf5b2",
   "0xfd113e7c1bc7a5424b376842645096287c92fc6a"
  ],
  "expected_day62_decayed": 216,
  "expected_remaining_listed": 1022,
  "expected_net_usd": 0.5934921525806247,
  "expected_net_hype": 0.009065864387346132
 },
 {
  "creator": "0x4a96c9bee54eef205c37846d378daf4636b9bff8",
  "copies": 117,
  "subscribers": [
   "0x11a677640329663de3d770703c9b9a515995f5b6",
   "0x4a96c9bee54eef205c37846d378daf4636b9bff8",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 144,
  "expected_remaining_listed": 525,
  "expected_net_usd": 0.4725593381778799,
  "expected_net_hype": 0.007218560272897129
 },
 {
  "creator": "0x3905f9b4022fd9cf379807645b5a3487b4f96566",
  "copies": 118,
  "subscribers": [
   "0x3905f9b4022fd9cf379807645b5a3487b4f96566",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 69,
  "expected_remaining_listed": 14,
  "expected_net_usd": 0.41377073354625654,
  "expected_net_hype": 0.006320537418181787
 },
 {
  "creator": "0xd41ca5101f2558d3ca77f2dbe5fe74371af9e99f",
  "copies": 117,
  "subscribers": [
   "0x9d4c20269a6bad594eb4f57cbfecf9d2aed00f00",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37",
   "0xf1e844fae89cd11a1790f016fa7a23bf1eeaf5b2"
  ],
  "expected_day62_decayed": 145,
  "expected_remaining_listed": 636,
  "expected_net_usd": 0.4111220205245196,
  "expected_net_hype": 0.006280077113944146
 },
 {
  "creator": "0xa748e1bcbb1e48038acda54fd81e4f8d6d1bb34d",
  "copies": 118,
  "subscribers": [
   "0xa748e1bcbb1e48038acda54fd81e4f8d6d1bb34d",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 142,
  "expected_net_usd": 0.28759819129062536,
  "expected_net_hype": 0.004393194061538398
 },
 {
  "creator": "0x11a677640329663de3d770703c9b9a515995f5b6",
  "copies": 118,
  "subscribers": [
   "0x11a677640329663de3d770703c9b9a515995f5b6",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 71,
  "expected_remaining_listed": 206,
  "expected_net_usd": 0.23330487061212385,
  "expected_net_hype": 0.003563838727571916
 },
 {
  "creator": "0xf1e844fae89cd11a1790f016fa7a23bf1eeaf5b2",
  "copies": 118,
  "subscribers": [
   "0x11a677640329663de3d770703c9b9a515995f5b6",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 71,
  "expected_remaining_listed": 207,
  "expected_net_usd": 0.2326218544921205,
  "expected_net_hype": 0.003553405343589673
 },
 {
  "creator": "0x307643d3c800cb04fedcf903393449b2a99a73d1",
  "copies": 118,
  "subscribers": [
   "0x307643d3c800cb04fedcf903393449b2a99a73d1",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 248,
  "expected_net_usd": 0.21191239575837115,
  "expected_net_hype": 0.003237058878688425
 },
 {
  "creator": "0xbcccf110f56c9da8a682ea4c42a14542a6af549f",
  "copies": 118,
  "subscribers": [
   "0xbcccf110f56c9da8a682ea4c42a14542a6af549f",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 73,
  "expected_remaining_listed": 270,
  "expected_net_usd": 0.20426032755147364,
  "expected_net_hype": 0.003120170032989608
 },
 {
  "creator": "0x09a51ba9b15241bffc46de8bd27d3bf2878ceafe",
  "copies": 118,
  "subscribers": [
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37",
   "0xf1e844fae89cd11a1790f016fa7a23bf1eeaf5b2"
  ],
  "expected_day62_decayed": 73,
  "expected_remaining_listed": 318,
  "expected_net_usd": 0.17547915263074615,
  "expected_net_hype": 0.00268052440733939
 },
 {
  "creator": "0x80094af18168950e0fcfe13e866fb2b14b516f5c",
  "copies": 118,
  "subscribers": [
   "0x80094af18168950e0fcfe13e866fb2b14b516f5c",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 73,
  "expected_remaining_listed": 318,
  "expected_net_usd": 0.17547915263074615,
  "expected_net_hype": 0.00268052440733939
 },
 {
  "creator": "0x0e3c4004a73ddd311f753892a1e6907bcf6514e2",
  "copies": 118,
  "subscribers": [
   "0x0e3c4004a73ddd311f753892a1e6907bcf6514e2",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 318,
  "expected_net_usd": 0.16952831073184263,
  "expected_net_hype": 0.00258962257247702
 },
 {
  "creator": "0x3dda81b648a6f297375d4d15350474a5bdb12d81",
  "copies": 118,
  "subscribers": [
   "0x3dda81b648a6f297375d4d15350474a5bdb12d81",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 318,
  "expected_net_usd": 0.16952831073184263,
  "expected_net_hype": 0.00258962257247702
 },
 {
  "creator": "0x66c65c6e83d89356aac89602ffc4724803bbce59",
  "copies": 118,
  "subscribers": [
   "0x66c65c6e83d89356aac89602ffc4724803bbce59",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 318,
  "expected_net_usd": 0.16952831073184263,
  "expected_net_hype": 0.00258962257247702
 },
 {
  "creator": "0xd2ae1b9aa5bea16728fd1d91c4abf95cafdc2711",
  "copies": 118,
  "subscribers": [
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37",
   "0xd2ae1b9aa5bea16728fd1d91c4abf95cafdc2711"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 319,
  "expected_net_usd": 0.16894887258572713,
  "expected_net_hype": 0.002580771389473678
 },
 {
  "creator": "0xf3d4ef171d8b7b93dfb4257dc52a64f0065f5f10",
  "copies": 118,
  "subscribers": [
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37",
   "0xf3d4ef171d8b7b93dfb4257dc52a64f0065f5f10"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 319,
  "expected_net_usd": 0.16894887258572713,
  "expected_net_hype": 0.002580771389473678
 },
 {
  "creator": "0x77627c94278a01db0dee9b3dbf804cf103e9f790",
  "copies": 118,
  "subscribers": [
   "0x77627c94278a01db0dee9b3dbf804cf103e9f790",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 379,
  "expected_net_usd": 0.13517144395215,
  "expected_net_hype": 0.002064805700603558
 },
 {
  "creator": "0x5528c8edb06389fa09d4ef6b2ca8ca54abe55d15",
  "copies": 118,
  "subscribers": [
   "0x5528c8edb06389fa09d4ef6b2ca8ca54abe55d15",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 443,
  "expected_net_usd": 0.10080858602634671,
  "expected_net_hype": 0.001539897311229944
 },
 {
  "creator": "0x6159fbe050ca486bb0b09406240b13b73e9a4b1e",
  "copies": 1,
  "subscribers": [
   "0x6159fbe050ca486bb0b09406240b13b73e9a4b1e",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37",
   "0xfb3001b626fa349ec68b70defedac53de24f9d33"
  ],
  "expected_day62_decayed": 25,
  "expected_remaining_listed": 0,
  "expected_net_usd": 0.09380170531805423,
  "expected_net_hype": 0.001432864
 },
 {
  "creator": "0xae7e30f77799c65541814ba8af68bc1b605a6962",
  "copies": 1,
  "subscribers": [
   "0xae7e30f77799c65541814ba8af68bc1b605a6962",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37",
   "0xdc6b533bc1c8046e445b4d5bfc379caa3e2d0438"
  ],
  "expected_day62_decayed": 25,
  "expected_remaining_listed": 0,
  "expected_net_usd": 0.09380170531805423,
  "expected_net_hype": 0.001432864
 },
 {
  "creator": "0x3b11f4f3206b7315b874f6f841fd001eb78e243e",
  "copies": 118,
  "subscribers": [
   "0x3b11f4f3206b7315b874f6f841fd001eb78e243e",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 72,
  "expected_remaining_listed": 519,
  "expected_net_usd": 0.06153540595461008,
  "expected_net_hype": 0.000939981502668649
 },
 {
  "creator": "0xfb3001b626fa349ec68b70defedac53de24f9d33",
  "copies": 1,
  "subscribers": [
   "0xae7e30f77799c65541814ba8af68bc1b605a6962",
   "0xc0d155b7b967d7ebf8f2a64efab3386367892e37"
  ],
  "expected_day62_decayed": 14,
  "expected_remaining_listed": 0,
  "expected_net_usd": 0.016956975591757982,
  "expected_net_hype": 0.000259025566666667
 },
 {
  "creator": "0x099a5369b147340e35eb22b8eaa5b93c741b01e6",
  "copies": 1,
  "subscribers": [
   "0x057d41df1a094aab7c7e5c7149964245287c4918"
  ],
  "expected_day62_decayed": 12,
  "expected_remaining_listed": 0,
  "expected_net_usd": 0.0036433474128947482,
  "expected_net_hype": 5.5653800000001e-05
 },
 {
  "creator": "0x2b9edffe570eee2e62903974d6afbbf2aeb13429",
  "copies": 1,
  "subscribers": [
   "0x5b41291fbe609f50630ac2c0a7f702c46060fe51"
  ],
  "expected_day62_decayed": 12,
  "expected_remaining_listed": 0,
  "expected_net_usd": 0.0036433474128947482,
  "expected_net_hype": 5.5653800000001e-05
 }
]
HYPE=float(os.environ.get("HYPE_USD","65.464486035")); ETH=float(os.environ.get("ETH_USD","1548.1270545"))
MIN_NET=float(os.environ.get("MIN_NET_USD","5.0"))
FUND_ETH=0.0065; FUND_HYPE=0.153853773195795351
EXIT_SLOPE=0.041660600918781286; EXIT_INTERCEPT=-3.854629601068984e-05
GASEPRICE=100_000_000
def rpc(method,params):
    req=urllib.request.Request(RPC,data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(),headers={"Content-Type":"application/json","User-Agent":"Mozilla/5.0"})
    r=json.loads(urllib.request.urlopen(req,timeout=40).read())
    if "error" in r: raise RuntimeError(r["error"])
    return r["result"]
def eth_call(to,data):
    return rpc("eth_call",[{"to":to,"data":data}, "latest"])
def enc_addr(a): return a[2:].lower().zfill(64)
def dec_uint(h): return int(h,16)
def dec_pair(h):
    d=h[2:]; return int(d[:64],16), int(d[64:128],16)
def gtc(x): return (x*x*10**18)//300000 + 10**15*x
def sell_price(sup,amt): return gtc(sup)-gtc(sup-amt)
def tx_gas(ln): return (896564+16649*ln)+21000+300*ln+2000
# chain checks
cid=int(rpc("eth_chainId",[]),16)
assert cid==999, f"ABORT: chain id {cid} != 999"
bh=rpc("eth_getBlockByNumber",["latest",False]); now=int(bh["timestamp"],16); blocknum=int(bh["number"],16)
code=rpc("eth_getCode",[KEYS,"latest"])
import subprocess
# keccak without external libs: call cast if present, else skip hash via eth_call? use cast keccak
try:
    kh=subprocess.check_output(["cast","keccak",code],text=True).strip().lower().replace("0x","")
except Exception as e:
    print("ABORT: cast keccak unavailable for code hash check:",e,file=sys.stderr); sys.exit(1)
assert (len(code)-2)//2==22858 and kh==CODE_HASH, f"ABORT: Keys code mismatch size={(len(code)-2)//2} hash={kh}"
def call_u(sel,arg): return dec_uint(eth_call(KEYS,sel+enc_addr(arg)))
owner="0x"+eth_call(KEYS,"0x8da5cb5b")[-40:]
assert owner.lower()==OWNER, f"ABORT: owner changed {owner}"
def call_noarg(sel): return dec_uint(eth_call(KEYS,sel))
assert call_noarg("0xd6e6eb9f")==200
assert call_noarg("0x0d29cc3e")==1000
assert call_noarg("0x271791af")==1000
assert call_noarg("0x6558954f")==86400
DIAG=os.environ.get("DIAGNOSTIC","0")=="1"
now_eval=now
if DIAG and os.environ.get("SIM_NOW"):
    now_eval=int(os.environ["SIM_NOW"])
if not DIAG and os.environ.get("ALLOW_EARLY","0")!="1" and now < MATURITY_TS:
    print(f"ABORT: maturity not reached: now={now} (block {blocknum}) < {MATURITY_TS}",file=sys.stderr); sys.exit(1)
gasprice=max(GASEPRICE,int(rpc("eth_gasPrice",[]),16))
total_onchain=0; total_keycost=0; total_gas=0; rows=[]
for item in PLAN:
    c=item["creator"]; subs=item["subscribers"]; copies=item["copies"]
    sup=call_u("0x9782e821",c)
    unl=call_u("0xef48d8af",c)
    if unl!=1: print(f"ABORT: creator {c} buy locked",file=sys.stderr); sys.exit(1)
    dec=0; R=0
    for s in subs:
        h=eth_call(KEYS,"0x4b5d088f"+enc_addr(c)+enc_addr(s)); bal,last=dec_pair(h)
        pe=(now_eval-last)//86400 if now_eval>=last else 0
        d=min(max(pe,0),bal); r=bal-d
        dec+=d; R+=r
    if dec<=0: print(f"ABORT: no pending decay for creator {c} (already claimed/reset?)",file=sys.stderr); sys.exit(1)
    if sup<dec: print(f"ABORT: supply {sup} < dec {dec} for {c}",file=sys.stderr); sys.exit(1)
    sellv=sell_price(sup+1,dec); subfee=(sellv*1000)//10000
    recv=(subfee//(R+copies))*copies
    buybase=gtc(sup+1)-gtc(sup); buyfee=(buybase*200)//10000; cost=buybase+buyfee
    ln=len(subs)+copies
    est_txgas=tx_gas(ln)
    if est_txgas>2_980_000: print(f"ABORT: creator {c} estimated tx gas {est_txgas} too close to 3M",file=sys.stderr); sys.exit(1)
    net=recv-cost-est_txgas*gasprice
    total_onchain+=net; total_keycost+=cost; total_gas+=est_txgas*gasprice
    rows.append({"creator":c,"supply":sup,"decayed":dec,"remaining_listed":R,"subscribers":len(subs),"copies":copies,"list_len":ln,"est_tx_gas":est_txgas,"subfee_hype":subfee/1e18,"fee_share_hype":recv/1e18,"buy_cost_hype":cost/1e18,"net_hype":net/1e18,"net_usd":net/1e18*HYPE})
net_hype=total_onchain/1e18
final_hype=FUND_HYPE+net_hype
after_usd=(EXIT_SLOPE*final_hype+EXIT_INTERCEPT-FUND_ETH)*ETH
print(f"preflight block={blocknum} now={now} pin_maturity_ts={MATURITY_TS} gasprice={gasprice}")
print(f"plan_creators={len(rows)} expected_onchain_net_hype={net_hype:.8f} onchain_usd={net_hype*HYPE:.4f} expected_after_bridge_usd={after_usd:.4f} upfront_key_cost_usd={total_keycost/1e18*HYPE:.4f} gas_usd={total_gas/1e18*HYPE:.4f}")
for r in rows:
    print(f"  {r['creator']} decayed={r['decayed']} R={r['remaining_listed']} copies={r['copies']} txGas={r['est_tx_gas']} netUSD={r['net_usd']:.4f}")
if after_usd < MIN_NET:
    print(f"ABORT: expected after-bridge net {after_usd:.4f} USD < MIN_NET_USD {MIN_NET:.2f}",file=sys.stderr); sys.exit(1)
print("PREFLIGHT OK: expected net after bridge >= MIN_NET_USD; state matches plan; safe to simulate/broadcast ONLY after explicit env confirmation.")
