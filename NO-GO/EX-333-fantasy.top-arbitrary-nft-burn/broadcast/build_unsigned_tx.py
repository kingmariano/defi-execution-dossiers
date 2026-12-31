#!/usr/bin/env python3
"""Build EX-333 buy(order,sig,true) calldata/tx JSON locally from PRIVATE_KEY env.
Never writes or prints the key; writes unsigned tx JSON to stdout. NO BROADCAST.
Usage: RPC_URL=https://mainnet.base.org PRIVATE_KEY=0x... TOKEN_ID=759342 ./build_unsigned_tx.py > my_tx.json
"""
import json, os, time, sys, urllib.request
from eth_account import Account
from eth_account.messages import encode_typed_data
from eth_abi import encode

EXCHANGE = "0x944477131278F358285e1750c278342BE42DEc35"
CARDS = "0x806aB8Efb6b0Db382A76972AD97Fa830EEd1274E"

def rpc(url, method, params):
    req = urllib.request.Request(url, data=json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params}).encode(), headers={"Content-Type":"application/json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        d = json.loads(r.read())
    if "error" in d: raise RuntimeError(d["error"])
    return d["result"]

def main():
    pk = os.environ.get("PRIVATE_KEY")
    rpc_url = os.environ.get("RPC_URL")
    if not pk or not rpc_url:
        sys.exit("Set RPC_URL and PRIVATE_KEY in env")
    acct = Account.from_key(pk)
    token_id = int(os.environ.get("TOKEN_ID", "759342"))
    salt = int(os.environ.get("ORDER_SALT", "310001"))
    ttl = int(os.environ.get("ORDER_TTL", str(86400)))
    block = rpc(rpc_url, "eth_getBlockByNumber", ["latest", False])
    now = int(block["timestamp"], 16)
    order = {
        "trader": acct.address,
        "side": 1,
        "collection": CARDS,
        "tokenId": token_id,
        "paymentToken": "0x0000000000000000000000000000000000000000",
        "price": 0,
        "expirationTime": now + ttl,
        "merkleRoot": "0x" + "00"*32,
        "salt": salt,
    }
    domain = {"name":"Exchange","version":"1","chainId":8453,"verifyingContract":EXCHANGE}
    types = {"Order":[
        {"name":"trader","type":"address"},{"name":"side","type":"uint8"},{"name":"collection","type":"address"},
        {"name":"tokenId","type":"uint256"},{"name":"paymentToken","type":"address"},{"name":"price","type":"uint256"},
        {"name":"expirationTime","type":"uint256"},{"name":"merkleRoot","type":"bytes32"},{"name":"salt","type":"uint256"}]}
    signable = encode_typed_data(full_message={"types":types,"primaryType":"Order","domain":domain,"message":order})
    sig = Account.sign_message(signable, private_key=pk).signature
    selector = bytes.fromhex("833989e0")  # buy((address,uint8,address,uint256,address,uint256,uint256,bytes32,uint256),bytes,bool)
    order_tuple_type = "(address,uint8,address,uint256,address,uint256,uint256,bytes32,uint256)"
    vals = (order["trader"], order["side"], order["collection"], order["tokenId"], order["paymentToken"], order["price"], order["expirationTime"], bytes.fromhex(order["merkleRoot"][2:]), order["salt"])
    data = "0x" + (selector + encode([order_tuple_type, "bytes", "bool"], [vals, sig, True])).hex()
    nonce = int(rpc(rpc_url, "eth_getTransactionCount", [acct.address, "latest"]), 16)
    out = {"chainId":8453,"from":acct.address,"to":EXCHANGE,"value":"0","data":data,"gas":"200000","nonce":nonce,"order":order,"explorer":"https://basescan.org/address/"+EXCHANGE}
    print(json.dumps(out, indent=2))

if __name__ == "__main__":
    main()
