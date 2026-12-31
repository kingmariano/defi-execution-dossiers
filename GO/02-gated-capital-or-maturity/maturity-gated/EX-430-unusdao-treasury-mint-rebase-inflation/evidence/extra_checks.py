#!/usr/bin/env python3
"""Extra live ownership/admin/rewardManager/holder/sibling checks for EX-430."""
import json, os, requests, datetime
from eth_utils import keccak, to_checksum_address
from eth_abi import encode, decode
HERE=os.path.dirname(os.path.abspath(__file__))
RPC="https://bsc-rpc.publicnode.com"
SEL=lambda s: keccak(text=s)[:4]
raw=[]
def rpc(method,params,tag=None):
    p={"jsonrpc":"2.0","id":len(raw)+1,"method":method,"params":params}
    r=requests.post(RPC,json=p,timeout=30).json(); raw.append({"tag":tag,"request":p,"response":r})
    return r.get("result"),r.get("error")
def call(to,sig,types=(),args=(),out=("uint256",)):
    to=to_checksum_address(to)
    args=[to_checksum_address(a) if isinstance(a,str) and a.startswith("0x") and len(a)==42 else a for a in args]
    data="0x"+(SEL(sig)+(encode(list(types),list(args)) if types else b"")).hex()
    res,err=rpc("eth_call",[{"to":to,"data":data},"latest"],tag=sig)
    if err: return {"ok":False,"error":err}
    v=decode(list(out),bytes.fromhex(res[2:]))
    return {"ok":True,"value":v[0] if len(v)==1 else list(v)}
head,_=rpc("eth_getBlockByNumber",["latest",False],"head")
block=int(head["number"],16)
UDO="0xB91Ec4F9D7D12A1aC145A7Ae3b78AFb45856C9c8"; SUDO="0x76D91700CE49968DC314a23287343Ed9A0571eD0"
ADD={
 "Treasury":"0x01CDdb5C0986B8521F93A9A5C6d84D6994a82742",
 "Staking":"0xC34AF465Aac5928afec7e3642BD8Ca7873a7F2b2",
 "Distributor":"0x9788E7Cbd9Ae8138D0EEE170ecBb67B09dcb0573",
 "ProxyAdmin":"0x5387eaCE35FC39d24169CB783b8881FB8F92555A",
 "DeployerEOA":"0x5D096B0D8AE121971387c1243896A0263580087c",
 "DAOSafe":"0xD21EeEd8775a816bCb0222F328eB4A026969D2Bf",
 "sUDO_farm":"0xdcfCf1d82a692C3cf21357cB85a0768D1C3a7957",
 "RandomClaim":"0x9505C2aAC47a21922ca562d36Ae8C3455F3aA8aE",
 "Bond_c8c1":"0xc8c1a828dba2447725ed82c8963cfea484468635",
 "LPBondHelper":"0x849e7846899241c186c38b4b86005a1dd7c3d2e7",
 "sUDO_BUSD_pair":"0x6e49031418a1f254e6fd6e280c0ec7a44bcc481b",
 "EarlyTreasury_0x8057":"0x805771EA1209b11ebb71264969CdB9110e62AFFD",
 "EarlyDistributor_0x1A09":"0x1A09644410A8c6E89fC9D77B8d4B555703701b27",
 "EarlyUDO_0x8459":"0x8459B1a4806e8C9c98Cc5B5776D36e1E0EA16d67",
 "EarlyStaking_0x1C2C":"0x1C2Cf26703F25BeD8815C6a8A468C5213c5ECcdA",
}
out={"checked_at_utc":datetime.datetime.now(datetime.UTC).isoformat(),"rpc":RPC,"block":block,"block_hash":head["hash"],
     "timestamp":int(head["timestamp"],16),"chain_id":56}
out["owners"]={
 "Treasury_owner":call(ADD["Treasury"],"owner()",out=("address",)),
 "Staking_owner":call(ADD["Staking"],"owner()",out=("address",)),
 "Distributor_owner":call(ADD["Distributor"],"owner()",out=("address",)),
 "ProxyAdmin_owner":call(ADD["ProxyAdmin"],"owner()",out=("address",)),
 "UDO_owner":call(UDO,"owner()",out=("address",)),
 "sUDO_owner":call(SUDO,"owner()",out=("address",)),
}
nonce,_=rpc("eth_getTransactionCount",[ADD["DeployerEOA"],"latest"],"deployer_nonce")
bal,_=rpc("eth_getBalance",[ADD["DeployerEOA"],"latest"],"deployer_bal")
code,_=rpc("eth_getCode",[ADD["DeployerEOA"],"latest"],"deployer_code")
out["deployer"]={"nonce":int(nonce,16),"balance_wei":int(bal,16),"is_contract":code!="0x"}
out["distributor_fresh"]={
 "nextEpochBlock":call(ADD["Distributor"],"nextEpochBlock()"),
 "epochLength":call(ADD["Distributor"],"epochLength()"),
 "info0":call(ADD["Distributor"],"info(uint256)",["uint256"],[0],("uint256","address")),
 "info1":call(ADD["Distributor"],"info(uint256)",["uint256"],[1],("uint256","address")),
}
# rewardManagers array
rms=[]
for i in range(20):
    r=call(ADD["Treasury"],"rewardManagers(uint256)",["uint256"],[i],("address",))
    if not r.get("ok"): break
    addr=r["value"]; code,_=rpc("eth_getCode",[addr,"latest"],f"rm_code_{i}")
    rms.append({"index":i,"address":addr,"code_size":len(bytes.fromhex(code[2:])) if code!="0x" else 0,
                "isRewardManager":call(ADD["Treasury"],"isRewardManager(address)",["address"],[addr],("bool",))})
out["rewardManagers"]=rms
# token balances and pair state
holders={}
for name,addr in ADD.items():
    holders[name]={"UDO":call(UDO,"balanceOf(address)",["address"],[addr]),"sUDO":call(SUDO,"balanceOf(address)",["address"],[addr])}
out["balances"]=holders
out["sUDO_BUSD_pair"]={
 "getReserves":call(ADD["sUDO_BUSD_pair"],"getReserves()",out=("uint112","uint112","uint32")),
 "token0":call(ADD["sUDO_BUSD_pair"],"token0()",out=("address",)),
 "token1":call(ADD["sUDO_BUSD_pair"],"token1()",out=("address",)),
}
# early family state
out["early_family"]={
 "EarlyDistributor_nextEpochBlock":call(ADD["EarlyDistributor_0x1A09"],"nextEpochBlock()"),
 "EarlyDistributor_epochLength":call(ADD["EarlyDistributor_0x1A09"],"epochLength()"),
 "EarlyDistributor_info0":call(ADD["EarlyDistributor_0x1A09"],"info(uint256)",["uint256"],[0],("uint256","address")),
 "EarlyUDO_totalSupply":call(ADD["EarlyUDO_0x8459"],"totalSupply()"),
 "EarlyTreasury_totalReserves":call(ADD["EarlyTreasury_0x8057"],"totalReserves()"),
 "EarlyTreasury_excessReserves":call(ADD["EarlyTreasury_0x8057"],"excessReserves()"),
 "EarlyUDO_balanceOf_EarlyStaking":call(ADD["EarlyUDO_0x8459"],"balanceOf(address)",["address"],[ADD["EarlyStaking_0x1C2C"]]),
 "EarlyUDO_busd_pair":call("0xca143ce32fe78f1f7019d7d551a6402fC5350c73","getPair(address,address)",["address","address"],[ADD["EarlyUDO_0x8459"],"0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56"],("address",)),
 "EarlyUDO_wbnb_pair":call("0xca143ce32fe78f1f7019d7d551a6402fC5350c73","getPair(address,address)",["address","address"],[ADD["EarlyUDO_0x8459"],"0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c"],("address",)),
}
out["rpc_log_count"]=len(raw)
json.dump({"result":out,"rpc_log":raw},open(os.path.join(HERE,"extra_checks.json"),"w"),indent=1)
print(json.dumps(out,indent=1))
