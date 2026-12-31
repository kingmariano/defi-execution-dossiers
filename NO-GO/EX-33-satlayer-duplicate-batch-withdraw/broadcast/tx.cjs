#!/usr/bin/env node
/*
 * EX-33 SatLayer / Cube LST Staking Hub — guarded Babylon Genesis (bbn-1) tx helper.
 *
 * NO-GO package: the on-chain bug is live but the extractable pool is 122.852493 BABY
 * (~$0.54), locked for unstaking_period=183600s (>24h). This script is read-only by default.
 * It NEVER broadcasts unless called with `--broadcast`, CONFIRM_BROADCAST=YES, and BBN_MNEMONIC.
 * No private key/mnemonic is stored in this repository.
 */
'use strict';

const crypto = require('crypto');
const { CosmWasmClient, SigningCosmWasmClient } = require('@cosmjs/cosmwasm');
const { DirectSecp256k1HdWallet } = require('@cosmjs/proto-signing');
const { toUtf8 } = require('@cosmjs/encoding');
const { GasPrice } = require('@cosmjs/stargate');

const CHAIN_ID = 'bbn-1';
const HUB = 'bbn1tng5u7fls4lyg356zkh2g32e80a286m8p2n0hqugc5467n9y6nksamehyj';
const CBABY = 'bbn17y5zvse30629t7r37xsdj73xsqp7qsdr7gpnh966wf5aslpn66rq5ekwsz';
const CODE_ID = 142;
const EXPECTED_CODE_HASH = 'a7d949501909faba40a939c12c18f7c0f18ed71298c3ca04e9a766bf9ed854b0';
const DENOM = 'ubbn';
const RPC_URL = process.env.BBN_RPC_URL || 'https://babylon-rpc.polkachu.com';
const LCD_URL = (process.env.BBN_LCD_URL || 'https://babylon-api.polkachu.com').replace(/\/$/, '');
const FEE_UBBN = BigInt(process.env.BBN_FEE_UBBN || '2000');
const GAS_LIMIT = BigInt(process.env.BBN_GAS_LIMIT || '500000');
const SAFETY_BPS = BigInt(process.env.SAFETY_BPS || '100'); // 1.00% buffer for 2-day exchange-rate drift

function usage() {
  console.log(`Usage:
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs preflight
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs plan [--json]
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs --dry-run
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs stake            # dry-run unless --broadcast
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs unstake          # dry-run unless --broadcast
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs withdraw         # needs BATCH_ID; dry-run unless --broadcast
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs --broadcast stake
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs --broadcast unstake
  NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs --broadcast withdraw  (requires CONFIRM_BROADCAST=YES)

Env:
  BBN_RPC_URL        Tendermint RPC endpoint (default ${RPC_URL})
  BBN_LCD_URL        LCD REST endpoint for code hash (default ${LCD_URL})
  BBN_MNEMONIC       Cosmos mnemonic; only needed for simulate + broadcast. Never printed.
  BBN_ADDRESS        Optional sender address for read/preflight/withdraw-dry-run without mnemonic.
  BBN_FEE_UBBN       Fee in ubbn (default ${FEE_UBBN})
  BBN_GAS_LIMIT      Gas limit (default ${GAS_LIMIT})
  SAFETY_BPS         Rate-drift buffer in bps (default 100 = 1%)
  BATCH_ID           Batch id for withdraw step
  CONFIRM_BROADCAST  Must equal YES for --broadcast
  BABY_PRICE_USD     Optional live price for USD display
`);
}

function parseDecimal18(str) {
  const s = String(str);
  const [intPart, fracRaw = ''] = s.split('.');
  const frac = (fracRaw + '0'.repeat(18)).slice(0, 18);
  return BigInt(intPart || '0') * 10n ** 18n + BigInt(frac);
}
function minBig(a, b) { return a < b ? a : b; }
function fmt(v) { return v.toString(); }
function fmtUsd(v) { return v === undefined ? 'n/a' : Number(v).toFixed(4); }

async function codeHashCheck() {
  const r = await fetch(`${LCD_URL}/cosmwasm/wasm/v1/code/${CODE_ID}`);
  if (!r.ok) throw new Error(`LCD code fetch failed: HTTP ${r.status}`);
  const j = await r.json();
  if (!j.data) throw new Error('LCD code response missing data');
  const wasm = Buffer.from(j.data, 'base64');
  const h = crypto.createHash('sha256').update(wasm).digest('hex');
  return { dataHash: j.code_info && j.code_info.data_hash, sha256: h, bytes: wasm.length,
           match: h.toLowerCase() === EXPECTED_CODE_HASH && String(j.code_info && j.code_info.data_hash).toLowerCase() === EXPECTED_CODE_HASH };
}

async function readState(client) {
  const [state, parameters, config, currentBatch, pending, hubBalance, tokenInfo, minter, height] = await Promise.all([
    client.queryContractSmart(HUB, { state: {} }),
    client.queryContractSmart(HUB, { parameters: {} }),
    client.queryContractSmart(HUB, { config: {} }),
    client.queryContractSmart(HUB, { current_batch: {} }),
    client.queryContractSmart(HUB, { pending_delegation: {} }),
    client.getBalance(HUB, DENOM),
    client.queryContractSmart(CBABY, { token_info: {} }),
    client.queryContractSmart(CBABY, { minter: {} }),
    client.getHeight(),
  ]);
  const block = await client.getBlock();
  const chainId = await client.getChainId();
  const contractInfo = await client.getContract(HUB);
  const rateScaled = parseDecimal18(state.lst_exchange_rate);
  const unclaimed = BigInt(state.unclaimed_unstaked_balance);
  const safeTarget = (unclaimed * (10000n - SAFETY_BPS)) / 10000n;
  const safeCbaby = (safeTarget * 10n ** 18n) / rateScaled;
  const maxCbaby = (unclaimed * 10n ** 18n) / rateScaled;
  return { chainId, height, block, contractInfo, state, parameters, config, currentBatch, pending,
           hubBalance, tokenInfo, minter, rateScaled, unclaimed, safeTarget, safeCbaby, maxCbaby };
}
// fee must be >= gasLimit * 0.002 ubbn = gasLimit * 2 / 1000 ubbn
function feeIsSane() { return FEE_UBBN * 1000n >= GAS_LIMIT * 2n; }

async function preflight(client) {
  const s = await readState(client);
  const chk = await codeHashCheck();
  console.log('=== EX-33 SatLayer / Cube LST Staking Hub preflight ===');
  console.log(JSON.stringify({
    chain_id: s.chainId,
    height: Number(s.height),
    block_time: s.block.header.time,
    contract: HUB,
    code_id: s.contractInfo.codeId,
    code_hash_live: chk.sha256,
    code_hash_expected: EXPECTED_CODE_HASH,
    code_hash_match: chk.match,
    wasm_bytes: chk.bytes,
    paused: s.parameters.paused,
    epoch_length_s: s.parameters.epoch_length,
    unstaking_period_s: s.parameters.unstaking_period,
    staking_coin_denom: s.parameters.staking_coin_denom,
    unclaimed_unstaked_balance_ubbn: fmt(s.unclaimed),
    unclaimed_baby: Number(s.unclaimed) / 1e6,
    lst_exchange_rate: s.state.lst_exchange_rate,
    total_staked_amount_ubbn: s.state.total_staked_amount,
    last_unbonded_time_unix: s.state.last_unbonded_time,
    last_processed_batch: s.state.last_processed_batch,
    current_batch_id: s.currentBatch.id,
    current_batch_requested_lst: s.currentBatch.requested_lst_token_amount,
    pending_staking_amount_ubbn: s.pending.pending_staking_amount,
    pending_unstaking_amount_ubbn: s.pending.pending_unstaking_amount,
    hub_bank_balance_ubbn: s.hubBalance.amount,
    cbaby_total_supply: s.tokenInfo.total_supply,
    cbaby_decimals: s.tokenInfo.decimals,
    cbaby_minter: s.minter.minter,
    safety_bps: Number(SAFETY_BPS),
    safe_target_ubbn: fmt(s.safeTarget),
    safe_cbaby_base_units: fmt(s.safeCbaby),
    max_cbaby_base_units: fmt(s.maxCbaby),
    fee_ubbn: fmt(FEE_UBBN),
    gas_limit: fmt(GAS_LIMIT),
    fee_sane_min_gas_price: feeIsSane(),
  }, null, 1));
  if (s.chainId !== CHAIN_ID) throw new Error(`Wrong chain id ${s.chainId}; expected ${CHAIN_ID}`);
  if (s.contractInfo.codeId !== CODE_ID) throw new Error(`Unexpected code_id ${s.contractInfo.codeId}`);
  if (!chk.match) throw new Error('Code hash mismatch: contract upgraded/changed');
  if (s.parameters.paused) throw new Error('Hub is paused');
  if (s.parameters.staking_coin_denom !== DENOM) throw new Error('Unexpected staking denom');
  if (!feeIsSane()) throw new Error('Fee below minimum gas price (0.002 ubbn/gas). Increase BBN_FEE_UBBN');
  if (s.unclaimed === 0n) throw new Error('unclaimed_unstaked_balance is zero; nothing to extract');
  return s;
}

function buildMessages(s, opts = {}) {
  const stakeMsg = { stake: {} };
  const unstakeMsg = { unstake: { amount: fmt(opts.unstakeAmount !== undefined ? opts.unstakeAmount : s.safeCbaby) } };
  return {
    stake: { contract: HUB, msg: stakeMsg, funds: [{ denom: DENOM, amount: fmt(s.safeTarget) }] },
    unstake: { contract: HUB, msg: unstakeMsg, funds: [] },
    withdraw: { contract: HUB, msg: { withdraw_unstaked_for_batches: { batch_ids: opts.batchIds || [] } }, funds: [] },
  };
}

function printPlan(s, priceUsd) {
  const msgs = buildMessages(s);
  const maxUsd = priceUsd ? Number(s.unclaimed) / 1e6 * priceUsd : undefined;
  const safeUsd = priceUsd ? Number(s.safeTarget) / 1e6 * priceUsd : undefined;
  console.log(JSON.stringify({
    chain_id: s.chainId,
    height: Number(s.height),
    block_time: s.block.header.time,
    hub: HUB,
    cbaby: CBABY,
    unclaimed_unstaked_balance_ubbn: fmt(s.unclaimed),
    max_gross_profit_baby: Number(s.unclaimed) / 1e6,
    max_gross_profit_usd: maxUsd,
    safe_target_ubbn: fmt(s.safeTarget),
    safe_target_baby: Number(s.safeTarget) / 1e6,
    safe_target_usd: safeUsd,
    stake_cbaby_minted_base_units: fmt(s.safeCbaby),
    expected_batch_id: s.currentBatch.id,
    expected_batch_id_note: 'current_batch.id before Unstake; Unstake stores wait-list under this id; if last_unbonded_time is older than epoch_length it also processes the batch immediately (history.time = tx time).',
    earliest_withdraw_after_unstake_seconds: s.parameters.unstaking_period,
    messages: msgs,
    unsigned_fee: { denom: DENOM, amount: fmt(FEE_UBBN), gas: fmt(GAS_LIMIT) },
    broadcast_requires: '--broadcast + CONFIRM_BROADCAST=YES + BBN_MNEMONIC',
  }, null, 1));
}

function encodeExecute(sender, contract, msg, funds = []) {
  return {
    typeUrl: '/cosmwasm.wasm.v1.MsgExecuteContract',
    value: { sender, contract, msg: toUtf8(JSON.stringify(msg)), funds },
  };
}

async function connectRead() {
  const client = await CosmWasmClient.connect(RPC_URL);
  return client;
}
async function connectSign() {
  const mnemonic = process.env.BBN_MNEMONIC;
  if (!mnemonic) throw new Error('BBN_MNEMONIC not set');
  const wallet = await DirectSecp256k1HdWallet.fromMnemonic(mnemonic, { prefix: 'bbn' });
  const [account] = await wallet.getAccounts();
  const client = await SigningCosmWasmClient.connectWithSigner(RPC_URL, wallet, { gasPrice: GasPrice.fromString('0.002ubbn') });
  return { client, sender: account.address };
}

function getSenderReadOnly() {
  if (process.env.BBN_ADDRESS) return process.env.BBN_ADDRESS;
  if (process.env.BBN_MNEMONIC) {
    // Derive only; never print mnemonic.
    return DirectSecp256k1HdWallet.fromMnemonic(process.env.BBN_MNEMONIC, { prefix: 'bbn' })
      .then((w) => w.getAccounts().then((a) => a[0].address));
  }
  return null;
}

async function main() {
  const argv = process.argv.slice(2);
  const broadcast = argv.includes('--broadcast');
  const cmd = argv.find((x) => !x.startsWith('--')) || (argv.includes('--dry-run') ? 'dryrun' : 'help');
  if (cmd === 'help' || !argv.length) { usage(); return; }
  if (cmd === 'preflight') {
    const client = await connectRead();
    await preflight(client);
    return;
  }
  if (cmd === 'plan' || cmd === 'dryrun' || cmd === '--dry-run') {
    const client = await connectRead();
    const s = await preflight(client);
    const price = process.env.BABY_PRICE_USD ? Number(process.env.BABY_PRICE_USD) : undefined;
    printPlan(s, price);
    if (cmd !== 'plan' && process.env.BBN_MNEMONIC) {
      // Read-only simulation attempt (never broadcasts).
      try {
        const { client: sc, sender } = await connectSign();
        const msgs = buildMessages(s);
        const enc = encodeExecute(sender, HUB, msgs.stake.msg, msgs.stake.funds);
        const gas = await sc.simulate(sender, [enc], 'EX-33 dry-run stake');
        console.log(`SIMULATE_STAKE_GAS=${gas} (read-only; no broadcast)`);
      } catch (e) {
        console.log(`SIMULATE_SKIPPED=${e.message} (read-only; no broadcast)`);
      }
    }
    return;
  }
  if (!['stake', 'unstake', 'withdraw'].includes(cmd)) { usage(); throw new Error(`Unknown command ${cmd}`); }
  const client = await connectRead();
  const s = await preflight(client);
  const sender = await getSenderReadOnly();
  const price = process.env.BABY_PRICE_USD ? Number(process.env.BABY_PRICE_USD) : undefined;
  if (cmd === 'stake') {
    const msgs = buildMessages(s);
    console.log('PLANNED_TX', JSON.stringify({ step: 'stake', sender, messages: [msgs.stake], fee: { denom: DENOM, amount: fmt(FEE_UBBN), gas: fmt(GAS_LIMIT) } }, null, 1));
    if (!broadcast) { console.log('DRY-RUN ONLY: no broadcast. Add --broadcast with CONFIRM_BROADCAST=YES and BBN_MNEMONIC.'); return; }
    if (process.env.CONFIRM_BROADCAST !== 'YES') throw new Error('Refusing broadcast: set CONFIRM_BROADCAST=YES');
    const { client: sc, sender: signer } = await connectSign();
    const bal = await sc.getBalance(signer, DENOM);
    if (BigInt(bal.amount) < s.safeTarget + FEE_UBBN) throw new Error(`Insufficient ubbn balance: have ${bal.amount}, need ${s.safeTarget + FEE_UBBN}`);
    const fee = { amount: [{ denom: DENOM, amount: fmt(FEE_UBBN) }], gas: fmt(GAS_LIMIT) };
    const res = await sc.execute(signer, HUB, msgs.stake.msg, fee, 'EX-33 stake', msgs.stake.funds);
    console.log('BROADCAST_RESULT', JSON.stringify({ step: 'stake', txHash: res.transactionHash, height: res.height, code: res.code, gasUsed: res.gasUsed }));
    return;
  }
  if (cmd === 'unstake') {
    if (!sender && broadcast) throw new Error('Sender required');
    let cbabyBal;
    if (sender) {
      const r = await client.queryContractSmart(CBABY, { balance: { address: sender } });
      cbabyBal = BigInt(r.balance);
    }
    const amount = cbabyBal === undefined ? s.safeCbaby : minBig(cbabyBal, s.safeCbaby);
    const msgs = buildMessages(s, { unstakeAmount: amount });
    console.log('PLANNED_TX', JSON.stringify({ step: 'unstake', sender, cbaby_balance: cbabyBal === undefined ? 'unknown(no sender)' : fmt(cbabyBal), amount_cbaby: fmt(amount), messages: [msgs.unstake], fee: { denom: DENOM, amount: fmt(FEE_UBBN), gas: fmt(GAS_LIMIT) } }, null, 1));
    if (!broadcast) { console.log('DRY-RUN ONLY: no broadcast. Add --broadcast with CONFIRM_BROADCAST=YES and BBN_MNEMONIC.'); return; }
    if (process.env.CONFIRM_BROADCAST !== 'YES') throw new Error('Refusing broadcast: set CONFIRM_BROADCAST=YES');
    if (amount <= 0n) throw new Error('No cBABY to unstake');
    const { client: sc, sender: signer } = await connectSign();
    const fee = { amount: [{ denom: DENOM, amount: fmt(FEE_UBBN) }], gas: fmt(GAS_LIMIT) };
    const res = await sc.execute(signer, HUB, msgs.unstake.msg, fee, 'EX-33 unstake', []);
    console.log('BROADCAST_RESULT', JSON.stringify({ step: 'unstake', txHash: res.transactionHash, height: res.height, code: res.code, gasUsed: res.gasUsed, expected_batch_id: s.currentBatch.id, earliest_withdraw_unix_approx: Math.floor(Date.parse(s.block.header.time) / 1000) + s.parameters.unstaking_period }));
    return;
  }
  if (cmd === 'withdraw') {
    const batchIdRaw = process.env.BATCH_ID;
    if (!batchIdRaw) throw new Error('BATCH_ID env required');
    const batchId = Number(batchIdRaw);
    if (!Number.isSafeInteger(batchId) || batchId < 1) throw new Error('Invalid BATCH_ID');
    if (!sender) throw new Error('Need BBN_ADDRESS or BBN_MNEMONIC to query unstake requests');
    const ur = await client.queryContractSmart(HUB, { unstake_requests: { address: sender } });
    const req = (ur.requests || []).find((r) => Number(r.batch_id) === batchId);
    if (!req) throw new Error(`No unstake request for batch ${batchId} for ${sender}`);
    const now = Math.floor(Date.parse(s.block.header.time) / 1000);
    const releaseAt = Number(req.time) + Number(s.parameters.unstaking_period);
    const releasedNow = Boolean(req.released) || now >= releaseAt;
    const msgs = buildMessages(s, { batchIds: [batchId, batchId] });
    const expectedWithdrawUbbn = BigInt(req.lst_amount) * parseDecimal18(req.applied_exchange_rate) / 10n ** 18n * 2n;
    console.log('PLANNED_TX', JSON.stringify({ step: 'withdraw', sender, batch_id: batchId, released: Boolean(req.released), release_at_unix: releaseAt, block_time_unix: now, eligible_now: releasedNow, duplicate_batch_ids: [batchId, batchId], expected_withdraw_ubbn: fmt(expectedWithdrawUbbn), messages: [msgs.withdraw], fee: { denom: DENOM, amount: fmt(FEE_UBBN), gas: fmt(GAS_LIMIT) } }, null, 1));
    if (!broadcast) { console.log('DRY-RUN ONLY: no broadcast. Add --broadcast with CONFIRM_BROADCAST=YES and BBN_MNEMONIC.'); return; }
    if (process.env.CONFIRM_BROADCAST !== 'YES') throw new Error('Refusing broadcast: set CONFIRM_BROADCAST=YES');
    if (!releasedNow) throw new Error(`Batch ${batchId} not mature until unix ${releaseAt} (${new Date(releaseAt * 1000).toISOString()})`);
    const { client: sc, sender: signer } = await connectSign();
    const fee = { amount: [{ denom: DENOM, amount: fmt(FEE_UBBN) }], gas: fmt(GAS_LIMIT) };
    const res = await sc.execute(signer, HUB, msgs.withdraw.msg, fee, 'EX-33 withdraw duplicate batch', []);
    console.log('BROADCAST_RESULT', JSON.stringify({ step: 'withdraw', txHash: res.transactionHash, height: res.height, code: res.code, gasUsed: res.gasUsed }));
    return;
  }
}

main().catch((e) => {
  console.error('ERROR:', e && e.message ? e.message : e);
  process.exit(1);
});
