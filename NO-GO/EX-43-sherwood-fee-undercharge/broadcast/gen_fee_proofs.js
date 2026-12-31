// Generates a valid deposit + split-withdrawal Groth16 proof pair for the live
// SherwoodVault USDG tree (epoch 0) and writes script/FeeProofData.sol.
// Env: RPC_URL (required), RECIPIENT (optional; derived from PRIVATE_KEY if absent),
//      SHERWOOD_NODE_MODULES (default /tmp/opencode/sherwood-contracts/node_modules),
//      CIRCUIT_BASE (default /tmp/opencode/sherwood-wallet-extension/public/circuits/transaction2),
//      OUT_SOL (default ./script/FeeProofData.sol).
// Never prints secrets. Requires one valid proof build (~seconds).
const crypto = require('crypto')
const fs = require('fs')
const path = require('path')
const NODE_MODULES = process.env.SHERWOOD_NODE_MODULES || '/tmp/opencode/sherwood-contracts/node_modules'
const { ethers } = require(path.join(NODE_MODULES, 'ethers'))
const { poseidon1, poseidon2, poseidon3, poseidon4 } = require(path.join(NODE_MODULES, 'poseidon-lite'))
const snarkjs = require(path.join(NODE_MODULES, 'snarkjs'))
if (!process.env.RPC_URL) { console.error('RPC_URL env required'); process.exit(1) }
if (!process.env.RECIPIENT && !process.env.PRIVATE_KEY) { console.error('RECIPIENT or PRIVATE_KEY env required'); process.exit(1) }
const RECIPIENT = process.env.RECIPIENT
  ? ethers.utils.getAddress(process.env.RECIPIENT)
  : new ethers.Wallet(process.env.PRIVATE_KEY).address
const provider = new ethers.providers.JsonRpcProvider(process.env.RPC_URL)
const VAULT = '0xf54013b8BE8fdFcF0CD1fD727c803F16c2450736'
const USDG = '0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168'
const V = 1000000000n
const AMT = 500000001n
const FEE = V - AMT
const ASSET = 546752078524806549824452760637979359403954000232n
const FIELD = BigInt('21888242871839275222246405745257275088548364400416034343698204186575808495617')
const abi = new ethers.utils.AbiCoder()
const toHex = (n, len = 32) => '0x' + BigInt(n).toString(16).padStart(len * 2, '0')
const P = (items) => {
  if (items.length === 1) return BigInt(poseidon1(items.map(BigInt)))
  if (items.length === 2) return BigInt(poseidon2(items.map(BigInt)))
  if (items.length === 3) return BigInt(poseidon3(items.map(BigInt)))
  if (items.length === 4) return BigInt(poseidon4(items.map(BigInt)))
  throw Error('len')
}
const rand = () => BigInt('0x' + crypto.randomBytes(31).toString('hex')) % FIELD
const key = (priv) => ({ priv: BigInt(priv), pub: P([BigInt(priv)]) })
const commit = (amount, k, blinding, mint) => P([BigInt(amount), k.pub, BigInt(blinding), BigInt(mint)])
const nullifier = (amount, k, blinding, mint, idx) => {
  const c = commit(amount, k, blinding, mint)
  const sig = P([k.priv, c, BigInt(idx)])
  return P([c, BigInt(idx), sig])
}
const extDataHashOf = (e) => BigInt(ethers.utils.keccak256(abi.encode(
  ['tuple(address recipient,int256 extAmount,address feeRecipient,uint256 fee,bytes encryptedOutput1,bytes encryptedOutput2,bytes32 swapParamsHash)'],
  [{ recipient: ethers.utils.getAddress(e.recipient), extAmount: e.extAmount.toString(), feeRecipient: ethers.utils.getAddress(e.feeRecipient), fee: e.fee.toString(), encryptedOutput1: e.encryptedOutput1, encryptedOutput2: e.encryptedOutput2, swapParamsHash: e.swapParamsHash }]
))) % FIELD
const CIRCUIT_BASE = process.env.CIRCUIT_BASE || '/tmp/opencode/sherwood-wallet-extension/public/circuits/transaction2'
async function prove(input) {
  const { proof } = await snarkjs.groth16.fullProve(input, CIRCUIT_BASE + '.wasm', CIRCUIT_BASE + '.zkey')
  return {
    pA: [BigInt(toHex(proof.pi_a[0])), BigInt(toHex(proof.pi_a[1]))],
    pB: [[BigInt(toHex(proof.pi_b[0][1])), BigInt(toHex(proof.pi_b[0][0]))], [BigInt(toHex(proof.pi_b[1][1])), BigInt(toHex(proof.pi_b[1][0]))]],
    pC: [BigInt(toHex(proof.pi_c[0])), BigInt(toHex(proof.pi_c[1]))],
  }
}
;(async () => {
  const vault = new ethers.Contract(VAULT, [
    'function currentEpoch(uint256) view returns (uint32)',
    'function treeIdOf(uint256,uint32) view returns (uint256)',
    'function nextIndex(uint256) view returns (uint32)',
    'function getLastRoot(uint256) view returns (bytes32)',
    'function filledSubtrees(uint256,uint256) view returns (bytes32)',
    'function zeros(uint256) view returns (bytes32)',
    'function isSpent(bytes32) view returns (bool)'
  ], provider)
  const epoch = await vault.currentEpoch(ASSET)
  const treeId = await vault.treeIdOf(ASSET, epoch)
  const nextIdx = Number(await vault.nextIndex(treeId))
  const root0 = await vault.getLastRoot(treeId)
  const zeros = []
  for (let i = 0; i <= 26; i++) zeros.push(await vault.zeros(i))
  const filled = []
  for (let i = 0; i <= 26; i++) filled.push(i === 0 ? zeros[0] : await vault.filledSubtrees(treeId, i))
  console.log('live tree: epoch', epoch, 'treeId', treeId, 'nextIdx', nextIdx, 'root0', root0, 'recipient', RECIPIENT)
  if (Number(epoch) !== 0 || nextIdx !== 690) {
    console.error('ABORT: live USDG tree state changed (epoch/nextIdx); refresh PoC before broadcasting')
    process.exit(2)
  }
  // deposit inputs (zero dummy notes) and output note V to RECIPIENT's key
  const kIn0 = key(rand()), kIn1 = key(rand())
  const bIn0 = rand(), bIn1 = rand()
  const kNote = key(rand()), bNote = rand()
  const kZ1 = key(rand()), bZ1 = rand()
  const cNote = commit(V, kNote, bNote, ASSET)
  const cZ1 = commit(0n, kZ1, bZ1, ASSET)
  const depExt = { recipient: RECIPIENT, extAmount: V, feeRecipient: RECIPIENT, fee: 0n, encryptedOutput1: '0x1234', encryptedOutput2: '0x', swapParamsHash: '0x' + '0'.repeat(64) }
  const depHash = extDataHashOf(depExt)
  const depInput = {
    root: root0,
    inputNullifier: [toHex(nullifier(0n, kIn0, bIn0, ASSET, 0)), toHex(nullifier(0n, kIn1, bIn1, ASSET, 0))],
    outputCommitment: [toHex(cNote), toHex(cZ1)],
    publicAmount: V.toString(),
    extDataHash: depHash.toString(),
    mintAddress: ASSET.toString(),
    inAmount: ['0', '0'],
    inPrivateKey: [kIn0.priv.toString(), kIn1.priv.toString()],
    inBlinding: [bIn0.toString(), bIn1.toString()],
    inPathIndices: [0, 0],
    inPathElements: [new Array(26).fill('0'), new Array(26).fill('0')],
    outAmount: [V.toString(), '0'],
    outBlinding: [bNote.toString(), bZ1.toString()],
    outPubkey: [kNote.pub.toString(), kZ1.pub.toString()],
  }
  const depProof = await prove(depInput)
  // post-deposit root and path for leaf nextIdx
  let cur = P([cNote, cZ1])
  let ci = Math.floor(nextIdx / 2)
  for (let i = 1; i < 26; i++) {
    let left, right
    if (ci % 2 === 0) { left = cur; right = BigInt(zeros[i]) } else { left = BigInt(filled[i]); right = cur }
    cur = P([left, right]); ci = Math.floor(ci / 2)
  }
  const root1 = toHex(cur)
  const pathElements = [toHex(cZ1)]
  for (let i = 1; i < 26; i++) {
    const bit = Math.floor(nextIdx / (2 ** i)) % 2
    pathElements.push(bit === 0 ? zeros[i] : filled[i])
  }
  const kIn2 = key(rand()), bIn2 = rand()
  const kOut2 = key(rand()), kOut3 = key(rand()), bO2 = rand(), bO3 = rand()
  const wIn0 = { amount: V, k: kNote, blinding: bNote, idx: nextIdx }
  const wIn1 = { amount: 0n, k: kIn2, blinding: bIn2, idx: 0 }
  const cOutW0 = commit(0n, kOut2, bO2, ASSET)
  const cOutW1 = commit(0n, kOut3, bO3, ASSET)
  const pub = (FIELD - V)
  const wExt = { recipient: RECIPIENT, extAmount: -AMT, feeRecipient: RECIPIENT, fee: FEE, encryptedOutput1: '0x1234', encryptedOutput2: '0x', swapParamsHash: '0x' + '0'.repeat(64) }
  const wHash = extDataHashOf(wExt)
  const wInput = {
    root: root1,
    inputNullifier: [toHex(nullifier(wIn0.amount, wIn0.k, wIn0.blinding, ASSET, wIn0.idx)), toHex(nullifier(wIn1.amount, wIn1.k, wIn1.blinding, ASSET, wIn1.idx))],
    outputCommitment: [toHex(cOutW0), toHex(cOutW1)],
    publicAmount: pub.toString(),
    extDataHash: wHash.toString(),
    mintAddress: ASSET.toString(),
    inAmount: [wIn0.amount.toString(), wIn1.amount.toString()],
    inPrivateKey: [wIn0.k.priv.toString(), wIn1.k.priv.toString()],
    inBlinding: [wIn0.blinding.toString(), wIn1.blinding.toString()],
    inPathIndices: [wIn0.idx, wIn1.idx],
    inPathElements: [pathElements, new Array(26).fill('0')],
    outAmount: ['0', '0'],
    outBlinding: [bO2.toString(), bO3.toString()],
    outPubkey: [kOut2.pub.toString(), kOut3.pub.toString()],
  }
  const wProof = await prove(wInput)
  const sol = `// SPDX-License-Identifier: MIT
// AUTO-GENERATED by gen_fee_proofs.js for SherwoodVault USDG tree at nextIdx=${nextIdx}. Do not hand-edit.
pragma solidity ^0.8.24;

library FeeProofData {
    address internal constant RECIPIENT = ${RECIPIENT};
    uint256 internal constant ASSET = ${ASSET};
    uint256 internal constant V = ${V};
    uint256 internal constant AMT = ${AMT};
    uint256 internal constant FEE = ${FEE};
    uint256 internal constant DEP_PUBLIC_AMOUNT = ${V};
    bytes32 internal constant DEP_ROOT = ${depInput.root};
    bytes32 internal constant DEP_EXTDATA_HASH = ${toHex(depHash)};
    bytes32 internal constant DEP_NULL0 = ${depInput.inputNullifier[0]};
    bytes32 internal constant DEP_NULL1 = ${depInput.inputNullifier[1]};
    bytes32 internal constant DEP_OUT0 = ${depInput.outputCommitment[0]};
    bytes32 internal constant DEP_OUT1 = ${depInput.outputCommitment[1]};
    uint256 internal constant DEP_PA0 = ${depProof.pA[0]};
    uint256 internal constant DEP_PA1 = ${depProof.pA[1]};
    uint256 internal constant DEP_PB00 = ${depProof.pB[0][0]};
    uint256 internal constant DEP_PB01 = ${depProof.pB[0][1]};
    uint256 internal constant DEP_PB10 = ${depProof.pB[1][0]};
    uint256 internal constant DEP_PB11 = ${depProof.pB[1][1]};
    uint256 internal constant DEP_PC0 = ${depProof.pC[0]};
    uint256 internal constant DEP_PC1 = ${depProof.pC[1]};
    uint256 internal constant WD_PUBLIC_AMOUNT = ${pub};
    bytes32 internal constant WD_ROOT = ${root1};
    bytes32 internal constant WD_EXTDATA_HASH = ${toHex(wHash)};
    bytes32 internal constant WD_NULL0 = ${wInput.inputNullifier[0]};
    bytes32 internal constant WD_NULL1 = ${wInput.inputNullifier[1]};
    bytes32 internal constant WD_OUT0 = ${wInput.outputCommitment[0]};
    bytes32 internal constant WD_OUT1 = ${wInput.outputCommitment[1]};
    uint256 internal constant WD_PA0 = ${wProof.pA[0]};
    uint256 internal constant WD_PA1 = ${wProof.pA[1]};
    uint256 internal constant WD_PB00 = ${wProof.pB[0][0]};
    uint256 internal constant WD_PB01 = ${wProof.pB[0][1]};
    uint256 internal constant WD_PB10 = ${wProof.pB[1][0]};
    uint256 internal constant WD_PB11 = ${wProof.pB[1][1]};
    uint256 internal constant WD_PC0 = ${wProof.pC[0]};
    uint256 internal constant WD_PC1 = ${wProof.pC[1]};
}
`
  const outSol = process.env.OUT_SOL || path.join(__dirname, 'script', 'FeeProofData.sol')
  fs.writeFileSync(outSol, sol)
  console.log('WROTE', outSol)
  process.exit(0)
})().catch((e) => { console.error(e); process.exit(1) })
