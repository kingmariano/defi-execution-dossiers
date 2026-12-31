#!/usr/bin/env python3
import json, urllib.request, time
from substrateinterface import SubstrateInterface
RPC='https://rpc.vara.network'
ZERO='0x'+'0'*64
GAS=750_000_000_000
DEC=10**12
P={
 'vuln_supertoken':'0x71de1ef1f4dec1a4fe862aa6c92747c8499bbf1af128625749027392709f4a72',
 'vuln_stream_core':'0xfbd656f8082749bc4d8949718d539b5affd76f3004857f889d73fba61013cfe4',
 'wvara':'0xf5e9cb1d1e46b0cda6578dd1684b30f281a45dfaa390e4945b7bfc8ab3e27f3d',
 'grow_token':'0x728d04df91561c66938053a4f5178f749da004ebd219ca05f7c090609a6f7163',
 'gvara_buffer':'0x1edcac5125401f93a1b08be8464c84ad94f24af7d4a31efa32237d0738991af7',
 'grow_wrapper':'0x4a9718de4055470963104a4c08e5154ad0c2c48a699996b59e861de9393bf347',
 'pure_gvara':'0x4b672cb263e26f5a6660fc2c0a3b906cd998eb45a1bb6cd5d447d106ce70eacb',
 'dep1':'0x868111d85b4c429dbf5f2d54111c580cd9bc12a53ac377760d89bfe2813e7410',
 'stream_core_v3':'0x8298c2eea5c6bbe55a9cfe72283b5399098fd6a54d9a2a14c2bedba8eea50659',
 'gvara_v3':'0x086c7257f39302f9346ed8b7d2839ef1c728fc04997b6056581c0b3f396710ee',
}
A='0x'+'aa'*32
B='0x'+'bb'*32

def ss(s):
    b=s.encode(); return bytes([len(b)<<2])+b
def route(svc,meth,args=b''):
    return ss(svc)+ss(meth)+args
def dec_str(b,o=0):
    x=b[o]; mode=x&3
    if mode==0: ln=x>>2; o+=1
    elif mode==1: ln=int.from_bytes(b[o:o+2],'little')>>2; o+=2
    elif mode==2: ln=int.from_bytes(b[o:o+4],'little')>>2; o+=4
    else: raise ValueError('big')
    return b[o:o+ln].decode(), o+ln
def rpc_raw(method,params):
    req={'jsonrpc':'2.0','id':1,'method':method,'params':params}
    r=urllib.request.Request(RPC,data=json.dumps(req).encode(),headers={'Content-Type':'application/json'})
    with urllib.request.urlopen(r,timeout=60) as f:
        return json.load(f)
def gear_call(program,payload,source=ZERO,value=0,block_hash=None):
    req={'source':source,'program':program,'payload':'0x'+payload.hex(),'gas_limit':GAS,'value':value,'at':block_hash}
    # actual RPC params: [source, program, payload, gas_limit, value, block_hash]
    params=[source,program,'0x'+payload.hex(),GAS,value,block_hash]
    raw=rpc_raw('gear_calculateReplyForHandle',params)
    res=(raw.get('result') or {})
    pay=res.get('payload')
    if not pay or pay=='0x': return None,raw
    return bytes.fromhex(pay[2:]),raw
def q(program,svc,meth,args=b'',source=ZERO,block_hash=None):
    b,raw=gear_call(program,route(svc,meth,args),source=source,block_hash=block_hash)
    if b is None:
        return {'error':raw.get('error') or (raw.get('result') or {}).get('code'),'raw_response':raw}
    try:
        o=0; s,o=dec_str(b,o); m,o=dec_str(b,o); pay=b[o:]
        if s not in ('StreamService','SuperTokenService'):
            raise ValueError('not sails route')
        return {'service':s,'method':m,'hex':pay.hex(),'bytes':len(pay),'raw_response':raw}
    except Exception:
        return {'unparsed_hex':b.hex(),'raw_response':raw}
def addr(a): return bytes.fromhex(a[2:])
def u128(v): return v.to_bytes(16,'little')
def decode_meta(h):
    b=bytes.fromhex(h); o=0
    name,o=dec_str(b,o); sym,o=dec_str(b,o); dec=b[o]; o+=1
    underlying='0x'+b[o:o+32].hex(); o+=32
    native=bool(b[o]); o+=1
    admin='0x'+b[o:o+32].hex(); o+=32
    supply=int.from_bytes(b[o:o+16],'little'); o+=16
    ctrls=int.from_bytes(b[o:o+4],'little'); o+=4
    return {'name':name,'symbol':sym,'decimals':dec,'underlying_token':underlying,'is_native_wrapper':native,'admin':admin,'total_supply_planck':supply,'total_supply_vara':supply/DEC,'flow_controller_count':ctrls}
def decode_u128(h): return int.from_bytes(bytes.fromhex(h),'little')

si=SubstrateInterface(url=RPC)
fh=rpc_raw('chain_getFinalizedHead',[])['result']
hdr=rpc_raw('chain_getHeader',[fh])['result']
num=int(hdr['number'],16)
print('finalized',num,fh)
ts=int.from_bytes(si.query('Timestamp','Now',block_hash=fh).value.to_bytes(8,'little'),'little') if False else si.query('Timestamp','Now',block_hash=fh).value
print('timestamp raw',ts)
out={'rpc':RPC,'finalized_block':num,'finalized_hash':fh,'header':hdr,'timestamp_ms':ts,'system_accounts':{},'raw_calls':{}}
for k in ['vuln_supertoken','vuln_stream_core','wvara','grow_token','gvara_buffer','grow_wrapper','pure_gvara','dep1']:
    a=si.query('System','Account',[P[k]],block_hash=fh).value['data']
    out['system_accounts'][k]={'address':P[k],'free_planck':a['free'],'free_vara':a['free']/DEC,'frozen_planck':a['frozen'],'reserved_planck':a['reserved'],'spendable_vara':max(0,a['free']-a['frozen'])/DEC}
for k in ['vuln_supertoken','vuln_stream_core','gvara_buffer','pure_gvara','grow_wrapper','wvara']:
    try:
        v=si.query('GearProgram','ProgramStorage',[P[k]],block_hash=fh).value
        out.setdefault('program_storage',{})[k]={'address':P[k],'value':json.loads(json.dumps(v,default=str))}
    except Exception as e: out.setdefault('program_storage',{})[k]={'address':P[k],'error':str(e)}

meta=q(P['vuln_supertoken'],'SuperTokenService','GetMeta',block_hash=fh)
out['vuln_meta']=decode_meta(meta['hex']) if 'hex' in meta else meta
out['vuln_total_supply']=decode_u128(q(P['vuln_supertoken'],'SuperTokenService','TotalSupply',block_hash=fh)['hex'])/DEC
b_admin=q(P['vuln_supertoken'],'SuperTokenService','BalanceOf',addr(P['dep1']),block_hash=fh)
out['admin_balance_vara']=decode_u128(b_admin['hex'])/DEC
out['admin_balance_raw']=b_admin
out['admin_account_state']=q(P['vuln_supertoken'],'SuperTokenService','GetAccountState',addr(P['dep1']),block_hash=fh)
out['is_flow_controller_stream_core']=q(P['vuln_supertoken'],'SuperTokenService','IsFlowController',addr(P['vuln_stream_core']),block_hash=fh)
out['is_flow_controller_attacker']=q(P['vuln_supertoken'],'SuperTokenService','IsFlowController',addr(A),block_hash=fh)
out['is_paused']=q(P['vuln_supertoken'],'SuperTokenService','IsPaused',block_hash=fh)
out['stream_core_get_supertoken_wvara']=q(P['vuln_stream_core'],'StreamService','GetSuperToken',addr(P['wvara']),block_hash=fh)
out['stream_core_config']=q(P['vuln_stream_core'],'StreamService','GetConfig',block_hash=fh)
tsv=q(P['vuln_stream_core'],'StreamService','TotalStreams',block_hash=fh)
out['stream_core_total_streams']=int.from_bytes(bytes.fromhex(tsv['hex']),'little') if 'hex' in tsv else tsv
R=10**15; D=R*3600
out['sim_create_stream_A_to_B']=q(P['vuln_stream_core'],'StreamService','CreateStream',addr(B)+addr(P['wvara'])+u128(R)+u128(D),source=A,block_hash=fh)
out['control_create_below_min']=q(P['vuln_stream_core'],'StreamService','CreateStream',addr(B)+addr(P['wvara'])+u128(R)+u128(D-1),source=A,block_hash=fh)
upd=addr(A)+addr(B)+u128(R)+b'\x01'
out['sim_updateflow_from_controller']=q(P['vuln_supertoken'],'SuperTokenService','UpdateFlow',upd,source=P['vuln_stream_core'],block_hash=fh)
out['control_updateflow_from_A']=q(P['vuln_supertoken'],'SuperTokenService','UpdateFlow',upd,source=A,block_hash=fh)
out['sim_unwrap_75_from_admin']=q(P['vuln_supertoken'],'SuperTokenService','UnwrapNative',u128(75*DEC),source=P['dep1'],block_hash=fh)
out['control_unwrap_76_from_admin']=q(P['vuln_supertoken'],'SuperTokenService','UnwrapNative',u128(76*DEC),source=P['dep1'],block_hash=fh)
out['control_unwrap_75_from_zero_A']=q(P['vuln_supertoken'],'SuperTokenService','UnwrapNative',u128(75*DEC),source=A,block_hash=fh)
# sibling 0x4b67 meta + unwrap test
m2=q(P['pure_gvara'],'SuperTokenService','GetMeta',block_hash=fh)
out['pure_gvara_meta']=decode_meta(m2['hex']) if 'hex' in m2 else m2
out['pure_gvara_total_supply']=q(P['pure_gvara'],'SuperTokenService','TotalSupply',block_hash=fh)
b2=q(P['pure_gvara'],'SuperTokenService','BalanceOf',addr(P['dep1']),block_hash=fh)
out['pure_gvara_admin_balance']=b2
out['pure_gvara_sim_unwrap_30_from_admin']=q(P['pure_gvara'],'SuperTokenService','UnwrapNative',u128(30*DEC),source=P['dep1'],block_hash=fh)
# 0x4a97 meta
m3=q(P['grow_wrapper'],'SuperTokenService','GetMeta',block_hash=fh)
out['grow_wrapper_meta']=decode_meta(m3['hex']) if 'hex' in m3 else m3
# 1edc buffer-aware meta/isPaused
m4=q(P['gvara_buffer'],'SuperTokenService','GetMeta',block_hash=fh)
out['buffer_gvara_meta']=decode_meta(m4['hex']) if 'hex' in m4 else m4
out['buffer_gvara_is_paused']=q(P['gvara_buffer'],'SuperTokenService','IsPaused',block_hash=fh)
# v3 stream core GetSuperToken(wvara)
out['stream_core_v3_get_supertoken']=q(P['stream_core_v3'],'StreamService','GetSuperToken',addr(P['wvara']),block_hash=fh)
open('/tmp/opencode/ex189/fresh.json','w').write(json.dumps(out,indent=1,default=str))
print(json.dumps({k:v for k,v in out.items() if k not in ('raw_calls',)},indent=1,default=str)[:6000])
