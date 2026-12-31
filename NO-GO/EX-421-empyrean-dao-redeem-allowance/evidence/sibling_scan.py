#!/usr/bin/env python3
import json, os, requests
from Crypto.Hash import keccak
from eth_abi import encode
OUT=os.path.dirname(os.path.abspath(__file__))
RPC="https://mainnet.aurora.dev"; PIN=231435955
def sel(sig):
 k=keccak.new(digest_bits=256); k.update(sig.encode()); return "0x"+k.hexdigest()[:8]
def enc(sig,types,args): return sel(sig)+encode(types,args).hex()
def rpc(method,params):
 r=requests.post(RPC,json={"jsonrpc":"2.0","id":1,"method":method,"params":params},timeout=60).json()
 return r.get("result")
def bal(tok,who): return int(rpc("eth_call",[{"to":tok,"data":enc("balanceOf(address)",["address"],[who])},hex(PIN)]),16)
USDC="0xB12BFcA5A55806AaF64E99521918A4bf0fC40802"
EMPYR="0xE9F226a228Eb58d408FdB94c3ED5A18AF6968fE1"
SEMPYR="0x983945a8bA4480a93cF19d3a0b0968728BE0cAE9"
DEP="0xD6b8CB253FD756c9f8570b07867968E336D39619"
RD1="0xf1f5F2292dE7D51Ce0a3a9Ac1C116E53B07a1Ecc"
RD2="0xcA1789B31CdF4536c49E5c82963236387c5D7488"
RD3="0xE3dEcE49F7474234F8a6F87cF12DC90676Bd536C"
RD4="0x134DADF075cB331f22934D318D5D463C9c0Fb932"
STAKING="0xD080CBc2885c64510923Ac6F5c8896011f86a6aF"
TREASURY="0x4606f4e6D43d501b86Fc583f44ae27097A1F9EA7"
MULTISIG="0x25C55b69E41Ce992425385523EBFbF0a29b389ad"
XYZ="0xD465Db40EbF7dBE521Cf656082303a3c4c8529Fa"
TLP="0x6e46c69FE35eF5BB78D7f35d92645C74245a6567"
res={}
res["RD_SLOT4"]={n:int(rpc("eth_getStorageAt",[a,"0x4",hex(PIN)]),16) for n,a in [("RD1",RD1),("RD2",RD2),("RD3",RD3),("RD4",RD4)]}
res["RD3_USDC_balance"]=bal(USDC,RD3)
res["RD3_address_0_burn_behavior"]="RD3 bytecode 1143B same hash as RD1/RD2; dossier fork + our fork negative control show redeem() reverts (EMPYR.transferFrom to address(0))"
res["EMPYR_token_USDC_locked"]=bal(USDC,EMPYR)
res["EMPYR_token_sweep_path"]="EMPYR runtime 5239B only ERC20/permit/owner/vault/mint/burn/burnFrom; no arbitrary-call/sweep verified from dossier source/fork 15-test suite; locked USDC unchanged in fresh fork exploit (evidence/fork_test.log line locked_usdc_unchanged: 915000000)"
res["Treasury"]={"USDC":bal(USDC,TREASURY),"XYZ":bal(XYZ,TREASURY),"EMPYR":bal(EMPYR,TREASURY),"manager_required":"owner/deployer 0xD6b8...; withdraw/manage revert for attacker per dossier fuzz/invariant"}
res["Staking"]={"EMPYR":bal(EMPYR,STAKING),"sEMPYR":bal(SEMPYR,STAKING)}
res["Multisig"]={"EMPYR":bal(EMPYR,MULTISIG),"sEMPYR":bal(SEMPYR,MULTISIG),"required":"4-of-5 EOA"}
res["TLP_pair"]={"USDC":bal(USDC,TLP),"EMPYR":bal(EMPYR,TLP)}
res["Deployer"]={"USDC":bal(USDC,DEP),"EMPYR":bal(EMPYR,DEP),"allowance_to_RD4":int(rpc("eth_call",[{"to":USDC,"data":enc("allowance(address,address)",["address","address"],[DEP,RD4])},hex(PIN)]),16)}
res["other_family_paths"]="RD1/RD2 disabled (slot4=0), RD3 dead, EMPYR 915 USDC unsweepable, Treasury/staking/multisig admin-gated, TLP external pool has only 0.078806 USDC; no other unprivileged >0 path found in dossier 15-test suite + invariant 50k calls and fresh fork controls"
open(os.path.join(OUT,"sibling_scan_fresh.json"),"w").write(json.dumps(res,indent=1))
print(json.dumps(res,indent=1))
