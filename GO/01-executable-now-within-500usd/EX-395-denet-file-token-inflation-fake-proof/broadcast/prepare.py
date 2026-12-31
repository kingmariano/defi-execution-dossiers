#!/usr/bin/env python3
"""Generate fresh proof constants for EX-395 for the current blockhash and attacker key.

Reads RPC_URL and PRIVATE_KEY from the environment. Never prints or writes the private key.
Run immediately before dry-run/broadcast the proof must be mined within 256 blocks (~8.5 min).
"""
import hashlib
import os
import sys

from eth_account import Account
from eth_utils import keccak
from web3 import Web3
from web3.middleware import geth_poa_middleware

DE = Web3.to_checksum_address("0x081Ec4c0e30159C8259BAD8F4887f83010a681DC")
TBY = Web3.to_checksum_address("0x1a9b54A3075119f1546C52cA0940551A6ce5d2D0")
POS = Web3.to_checksum_address("0x4d37D386462D16e25079E5c6d24f5176E64C4118")
STAKER2 = Web3.to_checksum_address("0x0F872713510626ECAfA51B8fb4c6c5D969840856")

POS_ABI = [
    {"name": "min_storage_require", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "uint256"}]},
    {"name": "getDifficulty", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "uint256"}]},
    {"name": "userStorageAddress", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "address"}]},
]
TBY_ABI = [
    {"name": "totalSupply", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "uint256"}]},
    {"name": "pairTokenBalance", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "uint256"}]},
    {"name": "currentPayinFee", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "uint16"}]},
    {"name": "getSystemReward", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "uint256"}]},
    {"name": "lastProofTime", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "uint256"}]},
    {"name": "minTimeToInflation", "type": "function", "stateMutability": "view", "inputs": [], "outputs": [{"type": "uint256"}]},
]
STAKER_ABI = [
    {"name": "getInterest", "type": "function", "stateMutability": "view", "inputs": [{"type": "uint256"}, {"type": "uint256"}], "outputs": [{"type": "uint256"}]},
]
US_ABI = [
    {"name": "getPeriodFromLastProof", "type": "function", "stateMutability": "view", "inputs": [{"type": "address"}], "outputs": [{"type": "uint256"}]},
    {"name": "getUserRootHash", "type": "function", "stateMutability": "view", "inputs": [{"type": "address"}], "outputs": [{"type": "bytes32"}, {"type": "uint256"}]},
]

SECP256K1_N = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141
TIME_30D = 2592000
DEC18 = 10**18
TIME_1Y = 31536000
GB_PER_TB = 1048576


def derive_b_key(pk: int) -> int:
    b = int.from_bytes(keccak(text=f"EX395-B:{pk}"), "big") % SECP256K1_N
    if b == 0:
        b = 1
    return b


def grind_file(prefix_byte: bytes, node: bytes, blockhash: bytes, difficulty: int, target: int) -> tuple[bytes, bytes, bytes]:
    nonce = 0
    while True:
        f = prefix_byte + nonce.to_bytes(8, "big")
        h = hashlib.sha256(f + node + blockhash).digest()
        if int.from_bytes(h, "big") % difficulty < target:
            leaf = hashlib.sha256(f).digest()
            return f, leaf, nonce
        nonce += 1


def make_root_leaf(file_bytes: bytes, sibling_hex: str):
    leaf = hashlib.sha256(file_bytes).digest()
    sib = bytes.fromhex(sibling_hex)
    root = hashlib.sha256(leaf + sib).digest()
    return root, leaf, sib


def sign_digest(pk: int, root: bytes, size: int, nonce: int = 0) -> bytes:
    digest = hashlib.sha256(root + size.to_bytes(32, "big") + nonce.to_bytes(32, "big")).digest()
    return Account.from_key(pk).unsafe_sign_hash(digest).signature


def hx(b: bytes) -> str:
    return "0x" + b.hex()


def main():
    rpc = os.environ.get("RPC_URL")
    pk_hex = os.environ.get("PRIVATE_KEY")
    if not rpc or not pk_hex:
        raise SystemExit("export RPC_URL and PRIVATE_KEY first")
    w3 = Web3(Web3.HTTPProvider(rpc, request_kwargs={"timeout": 60}))
    w3.middleware_onion.inject(geth_poa_middleware, layer=0)
    if not w3.is_connected():
        raise SystemExit("RPC_URL is not reachable")
    if w3.eth.chain_id != 137:
        raise SystemExit(f"wrong chain id {w3.eth.chain_id}; expected 137 (Polygon)")

    pk = int(pk_hex, 16)
    acct = Account.from_key(pk)
    A = acct.address
    b_pk = derive_b_key(pk)
    B = Account.from_key(b_pk).address

    blk = w3.eth.get_block("latest")
    pin = blk.number
    proof_blk = pin - 1
    proof_bh = bytes(w3.eth.get_block(proof_blk).hash)

    pos = w3.eth.contract(POS, abi=POS_ABI)
    tby = w3.eth.contract(TBY, abi=TBY_ABI)
    staker = w3.eth.contract(STAKER2, abi=STAKER_ABI)
    us_addr = pos.functions.userStorageAddress().call(block_identifier=pin)
    us = w3.eth.contract(us_addr, abi=US_ABI)

    min_size = pos.functions.min_storage_require().call(block_identifier=pin)
    difficulty = pos.functions.getDifficulty().call(block_identifier=pin)
    total_supply = tby.functions.totalSupply().call(block_identifier=pin)
    pair_bal = tby.functions.pairTokenBalance().call(block_identifier=pin)
    payin_fee = tby.functions.currentPayinFee().call(block_identifier=pin)
    reward_now = tby.functions.getSystemReward().call(block_identifier=pin)
    period_a_raw = us.functions.getPeriodFromLastProof(A).call(block_identifier=pin)
    root_a_old, nonce_a_old = us.functions.getUserRootHash(A).call(block_identifier=pin)
    borrow_fee = staker.functions.getInterest(75 * DEC18, 3600).call(block_identifier=pin)

    if root_a_old != b"\x00" * 32 or nonce_a_old != 0 or period_a_raw < TIME_30D:
        raise SystemExit("attacker A is not a fresh user (prior proof/root); use a fresh PRIVATE_KEY")
    tp_a = min(period_a_raw, TIME_30D)
    if tp_a != TIME_30D:
        raise SystemExit("fresh-user 30-day credit unavailable")

    deposit_tby = total_supply * (25 * DEC18) // pair_bal * (10000 - payin_fee) // 10000
    unit = DEC18 // TIME_1Y
    amount_returns1 = unit * TIME_30D * min_size // GB_PER_TB
    a_tby_lower = deposit_tby - borrow_fee - amount_returns1 + reward_now
    if a_tby_lower <= DEC18 // 1000:
        raise SystemExit("TBY after proof1 lower bound <= 0.001 TBY; abort")
    b_amt_lower = a_tby_lower - DEC18 // 1000
    size2 = b_amt_lower * GB_PER_TB // (unit * TIME_30D)
    if size2 > (1 << 64) - 1:
        raise SystemExit("size2 overflows uint64; stale reward too large")
    amount_returns2 = unit * TIME_30D * size2 // GB_PER_TB
    assert amount_returns2 <= b_amt_lower

    file_a, leaf_a, nonce_hex_a = grind_file(b"A" * 24, bytes.fromhex(A[2:]), proof_bh, difficulty, tp_a)
    file_b, leaf_b, nonce_hex_b = grind_file(b"B" * 24, bytes.fromhex(A[2:]), proof_bh, difficulty, TIME_30D)
    root_a, _, sib_a = make_root_leaf(file_a, "00" * 30 + "1234")
    root_b, _, sib_b = make_root_leaf(file_b, "00" * 30 + "5678")

    sig_a = sign_digest(pk, root_a, min_size)
    sig_b = sign_digest(b_pk, root_b, size2)

    content = f'''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// AUTO-GENERATED by prepare.py at block {pin}; do not reuse after ~256 blocks.
library ProofData {{
    address internal constant B = {B};
    uint32 internal constant PROOF_BLOCK = {proof_blk};
    uint64 internal constant SIZE1 = {min_size};
    uint64 internal constant SIZE2 = {size2};
    function ROOT_A() internal pure returns (bytes32) {{ return {hx(root_a)}; }}
    function ROOT_B() internal pure returns (bytes32) {{ return {hx(root_b)}; }}
    function SIG_A() internal pure returns (bytes memory) {{ return hex"{sig_a.hex()}"; }}
    function SIG_B() internal pure returns (bytes memory) {{ return hex"{sig_b.hex()}"; }}
    function FILE_A() internal pure returns (bytes memory) {{ return hex"{file_a.hex()}"; }}
    function FILE_B() internal pure returns (bytes memory) {{ return hex"{file_b.hex()}"; }}
    function PROOF_A() internal pure returns (bytes32[] memory p) {{
        p = new bytes32[](2); p[0] = {hx(leaf_a)}; p[1] = {hx(sib_a)};
    }}
    function PROOF_B() internal pure returns (bytes32[] memory p) {{
        p = new bytes32[](2); p[0] = {hx(leaf_b)}; p[1] = {hx(sib_b)};
    }}
}}
'''
    out_path = os.path.join(os.path.dirname(__file__), "script", "ProofData.sol")
    with open(out_path, "w") as f:
        f.write(content)
    print(f"wrote {out_path}")
    print(f"pin_block={pin} proof_block={proof_blk} proof_blockhash={hx(proof_bh)}")
    print(f"A={A} B={B} difficulty={difficulty} min_size={min_size} size2={size2}")
    print(f"reward_lower={reward_now} deposit_tby={deposit_tby} borrow_fee={borrow_fee} a_tby_lower={a_tby_lower}")
    print("Run forge dry-run/broadcast immediately (proof_block must stay inside 256-block blockhash window).")


if __name__ == "__main__":
    main()
