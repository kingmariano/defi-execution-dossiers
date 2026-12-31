#!/usr/bin/env python3
"""Regenerate broadcast/tx_nibiru.json for a receiver EOA address."""
import json, sys
from eth_utils import keccak
from eth_abi import encode

def build(receiver):
    sel = keccak(text='swapTokensMultipleV3ERC20ToNative(bytes32,string,string,address,uint256,(address,address,address,address,uint256,bytes,bool)[])')[:4]
    ff = '0xC8023EBcD005A572F0Ac3abB4bE7B86Ae5eF209F'
    zero = '0x0000000000000000000000000000000000000000'
    diamond = '0x926c22Dc753E543Cf9CaB75CeEB46ecf865d006a'
    enc = encode(
        ['bytes32','string','string','address','uint256','(address,address,address,address,uint256,bytes,bool)[]'],
        [b'\x00'*32, 'group21', 'group21', receiver, 0,
         [(ff, ff, zero, zero, 0, bytes.fromhex('0e8ae67f'), False)]])
    data = '0x' + (sel + enc).hex()
    return {'chainId': '0x1af4', 'to': diamond, 'value': '0x0', 'gas': '0x30d40', 'gasPrice': '0x0',
            'data': data, 'note': 'Unsigned tx; broadcast only after reviewing README abort conditions.'}

if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit('usage: encode_tx.py <receiver_address>')
    print(json.dumps(build(sys.argv[1]), indent=1))
