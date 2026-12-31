#!/usr/bin/env node
/*
 * EX-308 GhostMarket Incentives (Neo N3) guarded execution script.
 * DEFAULT MODE IS READ-ONLY DRY-RUN. No transaction is signed or sent unless:
 *   - argv contains --broadcast AND step
 *   - env CONFIRM_BROADCAST=YES
 *   - env NEO_PRIVATE_KEY is set (never printed)
 * RPC URL comes from env NEO_RPC_URL (no key-bearing URLs are embedded).
 */
'use strict';

const { tx, sc, wallet, u } = require('@cityofzion/neon-js');

const RPC_URL = process.env.NEO_RPC_URL || 'http://seed1.neo.org:10332';
const INCENTIVES = '0x77ea91034026654ba85ab0042dcc43b91ac6e442';
const GM = '0x9b049f1283515eef1d3f6ac610e1595ed25ca3e9';
const FLM = '0xf0151f528127558851b39c2cd8aa47da7418ab28';
const GAS = '0xd2a4cff31913016155e38e474a2c06d08be276cf';
const ROUTER = '0xf970f4ccecd765b63732b821775dc38c25d74f23';
const GOLDEN = { INC_UPDATE: 5, INC_NEF_CHECKSUM: 595538273, GM_UPDATE: 4, GM_NEF_CHECKSUM: 1749583954 };

function envBool(name) { return String(process.env[name] || '').toUpperCase() === 'YES'; }
function sleep(ms) { return new Promise((r) => setTimeout(r, ms)); }

async function rpcCall(method, params = []) {
  const res = await fetch(RPC_URL, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ jsonrpc: '2.0', id: 1, method, params }),
  });
  if (!res.ok) throw new Error(`RPC HTTP ${res.status} for ${method}`);
  const data = await res.json();
  if (data.error) throw new Error(`RPC ${method}: ${JSON.stringify(data.error)}`);
  return data.result;
}

function buildCall(fn, args = []) {
  const sb = new sc.ScriptBuilder();
  sb.emitContractCall({ scriptHash: INCENTIVES.slice(2), operation: fn, callFlags: 15, args });
  return sb.build();
}

function buildRouterCall(fn, args = []) {
  const sb = new sc.ScriptBuilder();
  sb.emitContractCall({ scriptHash: ROUTER.slice(2), operation: fn, callFlags: 15, args });
  return sb.build();
}

function buildTokenCall(token, fn, args = []) {
  const sb = new sc.ScriptBuilder();
  sb.emitContractCall({ scriptHash: token.slice(2), operation: fn, callFlags: 15, args });
  return sb.build();
}

function stackValue(res, idx = 0) {
  if (!res || !res.stack || !res.stack[idx]) return null;
  return res.stack[idx].value;
}

async function preflight() {
  const height = await rpcCall('getblockcount');
  const blockHash = await rpcCall('getblockhash', [height - 1]);
  const block = await rpcCall('getblock', [blockHash, true]);
  const coin = Number(block.time) / 1000;
  if (!Number.isFinite(coin) || coin < 1700000000) throw new Error('unexpected N3 block time');
  const inc = await rpcCall('getcontractstate', [INCENTIVES]);
  const gm = await rpcCall('getcontractstate', [GM]);
  if (inc.updatecounter !== GOLDEN.INC_UPDATE || inc.nef.checksum !== GOLDEN.INC_NEF_CHECKSUM)
    throw new Error(`Incentives hashes changed: update=${inc.updatecounter} checksum=${inc.nef.checksum}`);
  if (gm.updatecounter !== GOLDEN.GM_UPDATE || gm.nef.checksum !== GOLDEN.GM_NEF_CHECKSUM)
    throw new Error(`GM hashes changed: update=${gm.updatecounter} checksum=${gm.nef.checksum}`);
  const method = inc.manifest.abi.methods.find((m) => m.name === 'nep17Transfer');
  if (!method || method.safe === true) throw new Error('nep17Transfer missing or marked safe');
  const pausedRes = await rpcCall('invokefunction', [INCENTIVES, 'isPaused', []]);
  const paused = stackValue(pausedRes) === true;
  const balArgs = [{ type: 'Hash160', value: GM.slice(2) }, { type: 'Hash160', value: INCENTIVES.slice(2) }];
  const balRes = await rpcCall('invokefunction', [GM, 'balanceOf', [balArgs[1]]]);
  const gmBal = BigInt(stackValue(balRes) || '0');
  const pairGmFlm = '0xf23221a92c29beffbea6e46c681c8380d9794579';
  const pairFlmGas = '0x171d791c0301c332cfe95c6371ee32965e34b606';
  const reserves = {};
  for (const [name, pair] of [['gm_flm', pairGmFlm], ['flm_gas', pairFlmGas]]) {
    reserves[name] = {
      r0: BigInt(stackValue(await rpcCall('invokefunction', [pair, 'getReserve0', []]))),
      r1: BigInt(stackValue(await rpcCall('invokefunction', [pair, 'getReserve1', []]))),
    };
  }
  const quoteRes = await rpcCall('invokefunction', [ROUTER, 'getAmountsOut', [
    { type: 'Integer', value: gmBal.toString() },
    { type: 'Array', value: [GM, FLM, GAS].map((h) => ({ type: 'Hash160', value: h.slice(2) })) },
  ]]);
  const amounts = quoteRes.stack[0].value.map((x) => BigInt(x.value));
  const policyFee = BigInt(stackValue(await rpcCall('invokefunction', ['0xcc5e4edd9f5f8dba8bb65734541df7a1c081c67b', 'getFeePerByte', []])));
  return { height, blockHash, blockTime: coin, paused, gmBal, reserves, amounts, policyFee, incUpdate: inc.updatecounter, gmUpdate: gm.updatecounter };
}

function recipientAddress() {
  if (process.env.NEO_RECIPIENT) return process.env.NEO_RECIPIENT;
  return wallet.getAddressFromScriptHash('11223344556677889900aabbccddeeff11223344');
}

function scriptHashFromAddress(addr) { return new wallet.Account(addr).scriptHash; }

async function simulate(scriptHex, signer = null) {
  const signers = signer ? [new tx.Signer({ account: signer.scriptHash, scopes: tx.WitnessScope.Global })] : [];
  const b64 = u.HexString.fromHex(scriptHex).toBase64();
  return rpcCall('invokescript', [b64, signers.map((s) => s.toJson())]);
}

async function sendTx(scriptHex, systemFee, account, pre) {
  const version = await rpcCall('getversion');
  const magic = version.protocol.network;
  let t = new tx.Transaction({
    systemFee: Number(systemFee),
    networkFee: 0,
    validUntilBlock: pre.height + 100,
    attributes: [],
    signers: [{ account: account.scriptHash, scopes: tx.WitnessScope.Global }],
    script: scriptHex,
  });
  const verHex = wallet.getVerificationScriptFromPublicKey(account.publicKey);
  const verLen = verHex.length / 2;
  const witnessBytes = 1 + 66 + 1 + verLen; // varint + invocation(0c40+sig64) + varint + verification
  const sizeWithWitness = t.size + witnessBytes;
  const netFee = Number((BigInt(sizeWithWitness) * pre.policyFee) + 1000n);
  t = new tx.Transaction({
    systemFee: Number(systemFee),
    networkFee: netFee,
    validUntilBlock: pre.height + 100,
    attributes: [],
    signers: [{ account: account.scriptHash, scopes: tx.WitnessScope.Global }],
    script: scriptHex,
  });
  t.sign(account, magic); // signing occurs only in explicit broadcast mode
  const b64 = u.HexString.fromHex(t.serialize(true)).toBase64();
  const txid = await rpcCall('sendrawtransaction', [b64]);
  console.log('BROADCAST_SENT', txid);
  return txid;
}

async function waitTx(txid, tries = 30) {
  for (let i = 0; i < tries; i++) {
    await sleep(1500);
    const log = await rpcCall('getapplicationlog', [txid]);
    if (log && log.executions && log.executions.length) return log;
  }
  throw new Error(`timeout waiting for ${txid}`);
}

async function runDrain(pre, broadcast, account) {
  const rcpt = recipientAddress();
  const rcptHash = scriptHashFromAddress(rcpt).replace(/^0x/, '');
  const args = [
    sc.ContractParam.hash160(GM),
    sc.ContractParam.hash160(INCENTIVES),
    sc.ContractParam.hash160(rcpt),
    sc.ContractParam.integer(pre.gmBal.toString()),
    sc.ContractParam.byteArray(''),
  ];
  const script = buildCall('nep17Transfer', args);
  console.log('DRAIN_PARAMS', JSON.stringify({ incentives: INCENTIVES, gm: GM, from: INCENTIVES, to: rcpt, amountRaw: pre.gmBal.toString(), amount: Number(pre.gmBal) / 1e8 }));
  console.log('DRAIN_ROUTE_QUOTE', JSON.stringify({ gmIn: pre.amounts[0].toString(), flmOut: pre.amounts[1].toString(), gasOut: pre.amounts[2].toString(), flmWhole: Number(pre.amounts[1]) / 1e8, gasWhole: Number(pre.amounts[2]) / 1e8 }));
  const sim = await simulate(script);
  console.log('DRAIN_SIM', JSON.stringify({ state: sim.state, exception: sim.exception || null, gasconsumed: sim.gasconsumed, notifications: (sim.notifications || []).map((n) => ({ eventname: n.eventname, contract: n.contract })) }));
  if (sim.state !== 'HALT') throw new Error('drain simulation did not HALT');
  const transfer = (sim.notifications || []).find((n) => n.contract.toLowerCase() === GM.toLowerCase() && n.eventname === 'Transfer');
  if (!transfer) throw new Error('drain simulation produced no GM Transfer notification');
  if (stackValue(sim) !== true) throw new Error('drain simulation returned non-true');
  if (!broadcast) return null;
  if (pre.paused) throw new Error('Incentives is paused');
  if (pre.gmBal <= 0n) throw new Error('GM balance is zero');
  const sysFee = BigInt(sim.gasconsumed || '0') + 50000n;
  return sendTx(script, sysFee, account, pre);
}

async function runSwap(pre, broadcast, account, fromToken, toToken, label) {
  const fromBalRes = await rpcCall('invokefunction', [fromToken, 'balanceOf', [{ type: 'Hash160', value: account ? account.scriptHash : '11223344556677889900aabbccddeeff11223344' }]]);
  const amountIn = BigInt(stackValue(fromBalRes) || '0');
  if (amountIn <= 0n) throw new Error(`${label}: zero ${fromToken} balance at sender`);
  const path = [fromToken, toToken];
  const qRes = await rpcCall('invokefunction', [ROUTER, 'getAmountsOut', [
    { type: 'Integer', value: amountIn.toString() },
    { type: 'Array', value: path.map((h) => ({ type: 'Hash160', value: h.slice(2) })) },
  ]]);
  const amounts = qRes.stack[0].value.map((x) => BigInt(x.value));
  const slippageBps = BigInt(process.env.SLIPPAGE_BPS || '100');
  const minOut = amounts[1] * (10000n - slippageBps) / 10000n;
  const deadline = Math.floor(pre.blockTime) + 600;
  const sender = account ? account.scriptHash : scriptHashFromAddress(recipientAddress());
  const args = [
    sc.ContractParam.hash160(sender),
    sc.ContractParam.integer(amountIn.toString()),
    sc.ContractParam.integer(minOut.toString()),
    sc.ContractParam.array(path.map((h) => sc.ContractParam.hash160(h))),
    sc.ContractParam.integer(deadline),
  ];
  const script = buildRouterCall('swapTokenInForTokenOut', args);
  console.log(label, JSON.stringify({ sender, amountIn: amountIn.toString(), quoteOut: amounts[1].toString(), minOut: minOut.toString(), slippageBps: Number(slippageBps), deadline }));
  const sim = await simulate(script, account || { scriptHash: sender });
  console.log(label + '_SIM', JSON.stringify({ state: sim.state, exception: sim.exception || null, gasconsumed: sim.gasconsumed }));
  if (sim.state !== 'HALT') throw new Error(`${label} simulation did not HALT`);
  if (!broadcast) return null;
  const sysFee = BigInt(sim.gasconsumed || '0') + 50000n;
  return sendTx(script, sysFee, account, pre);
}

async function runSendGas(pre, broadcast, account) {
  const to = process.env.CEX_GAS_ADDRESS;
  if (!to) throw new Error('CEX_GAS_ADDRESS env required for sendgas');
  const sender = account ? account.scriptHash : scriptHashFromAddress(recipientAddress());
  const balRes = await rpcCall('invokefunction', [GAS, 'balanceOf', [{ type: 'Hash160', value: sender.slice(2) }]]);
  const bal = BigInt(stackValue(balRes) || '0');
  const reserve = 500000n; // 0.005 GAS for tx fees
  if (bal <= reserve) throw new Error('GAS balance too low');
  const amount = bal - reserve;
  const args = [
    sc.ContractParam.hash160(sender),
    sc.ContractParam.hash160(to),
    sc.ContractParam.integer(amount.toString()),
    sc.ContractParam.any(null),
  ];
  const script = buildTokenCall(GAS, 'transfer', args);
  console.log('SENDGAS', JSON.stringify({ from: sender, to, amountRaw: amount.toString(), amount: Number(amount) / 1e8 }));
  const sim = await simulate(script, account || { scriptHash: sender });
  console.log('SENDGAS_SIM', JSON.stringify({ state: sim.state, exception: sim.exception || null, gasconsumed: sim.gasconsumed }));
  if (sim.state !== 'HALT') throw new Error('sendgas simulation did not HALT');
  if (!broadcast) return null;
  const sysFee = BigInt(sim.gasconsumed || '0') + 50000n;
  return sendTx(script, sysFee, account, pre);
}

async function main() {
  const argv = process.argv.slice(2);
  const broadcast = argv.includes('--broadcast');
  const stepIdx = argv.indexOf('--step');
  const step = stepIdx >= 0 ? argv[stepIdx + 1] : (broadcast ? 'drain' : 'drain');
  if (broadcast) {
    if (!envBool('CONFIRM_BROADCAST')) throw new Error('Broadcast refused: set CONFIRM_BROADCAST=YES explicitly');
    if (!process.env.NEO_PRIVATE_KEY) throw new Error('Broadcast refused: NEO_PRIVATE_KEY env missing');
  }
  const pre = await preflight();
  console.log('NEO_PREFLIGHT', JSON.stringify({ rpc_env: 'NEO_RPC_URL', height: pre.height, blockHash: pre.blockHash, blockTime: pre.blockTime, paused: pre.paused, incentivesUpdate: pre.incUpdate, gmUpdate: pre.gmUpdate, gmBalanceRaw: pre.gmBal.toString(), gmBalance: Number(pre.gmBal) / 1e8, policyFeePerByte: pre.policyFee.toString() }));
  if (pre.paused) throw new Error('Incentives is paused');
  if (pre.gmBal <= 0n) throw new Error('GM balance already drained');
  const account = broadcast ? new wallet.Account(process.env.NEO_PRIVATE_KEY) : (process.env.NEO_ADDRESS ? { scriptHash: scriptHashFromAddress(process.env.NEO_ADDRESS) } : null);
  if (broadcast) console.log('SENDER', account.address, account.scriptHash);
  let txid = null;
  if (step === 'drain') txid = await runDrain(pre, broadcast, account);
  else if (step === 'swap1') txid = await runSwap(pre, broadcast, account, GM, FLM, 'SWAP1_GM_FLM');
  else if (step === 'swap2') txid = await runSwap(pre, broadcast, account, FLM, GAS, 'SWAP2_FLM_GAS');
  else if (step === 'sendgas') txid = await runSendGas(pre, broadcast, account);
  else if (step === 'all') {
    txid = await runDrain(pre, broadcast, account);
    if (broadcast) { console.log('WAITING_FOR_DRAIN', txid); await waitTx(txid); const pre2 = await preflight(); txid = await runSwap(pre2, broadcast, account, GM, FLM, 'SWAP1_GM_FLM'); console.log('WAITING_FOR_SWAP1', txid); await waitTx(txid); const pre3 = await preflight(); txid = await runSwap(pre3, broadcast, account, FLM, GAS, 'SWAP2_FLM_GAS'); console.log('WAITING_FOR_SWAP2', txid); await waitTx(txid); }
  } else throw new Error('unknown step: ' + step);
  if (!broadcast) console.log('DRY_RUN_OK (no key used, no transaction signed or sent)');
  else if (txid) console.log('TXID', txid);
}

main().catch((e) => { console.error('ERROR', e.message); process.exit(1); });
