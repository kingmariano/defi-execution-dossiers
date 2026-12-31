#!/usr/bin/env node
// Zero-dependency read-only preflight for EX-339 (Daejin CLOB market 883).
// Decodes the live ClobMarket account and ABORTS unless lp_fees > 0 && lp_shares == 0 && active.
const RPC = process.env.SOLANA_RPC_URL || 'https://api.mainnet-beta.solana.com';
const MARKET = 'BVQYgySANQ6TVhx1vhkfdtvAYKbXCigkafRAvUTkt4Uk';
const MIN_LIQUIDITY_USDC = 50;
async function rpc(method, params) {
  const res = await fetch(RPC, { method: 'POST', headers: {'content-type':'application/json'},
    body: JSON.stringify({jsonrpc:'2.0', id:1, method, params}) });
  const j = await res.json();
  if (j.error) throw new Error(JSON.stringify(j.error));
  return j.result;
}
(async () => {
  const acc = await rpc('getAccountInfo', [MARKET, {encoding:'base64', commitment:'finalized'}]);
  if (!acc || !acc.value) throw new Error('market account not found');
  const slot = acc.context.slot;
  const data = Buffer.from(acc.value.data[0], 'base64');
  if (data.length !== 364) throw new Error('unexpected ClobMarket data length ' + data.length);
  const marketId = data.readBigUInt64LE(8);
  const resolved = data[120] !== 0, voided = data[122] !== 0, paused = data[131] !== 0;
  const lpFees = data.readBigUInt64LE(218);
  const lpShares = data.readBigUInt64LE(226);
  const accFeePerShare = data.readBigUInt64LE(266);
  console.log(JSON.stringify({slot, market: MARKET, marketId: Number(marketId), resolved, voided, paused,
    lp_fees_raw: lpFees.toString(), lp_fees_usdc: Number(lpFees)/1e6,
    lp_shares_raw: lpShares.toString(), lp_shares_usdc: Number(lpShares)/1e6,
    acc_fee_per_share: accFeePerShare.toString(), min_liquidity_usdc: MIN_LIQUIDITY_USDC}, null, 2));
  if (resolved || voided || paused) {
    console.error('ABORT: market is resolved/voided/paused; add_liquidity is blocked (MarketInactive).');
    process.exit(2);
  }
  if (lpFees === 0n || lpShares !== 0n) {
    console.error('ABORT: orphan-fee precondition failed: need lp_fees>0 and lp_shares==0 at the same slot.');
    console.error('       Live state: lp_fees=' + lpFees + ' raw, lp_shares=' + lpShares + ' raw. Opportunity already captured or never existed.');
    process.exit(3);
  }
  if (lpFees < BigInt(MIN_LIQUIDITY_USDC) * 1000000n) {
    console.error('ABORT: lp_fees below 50 USDC economic threshold.');
    process.exit(4);
  }
  console.log('PRECONDITIONS OK: if broadcasting, set CONFIRM_BROADCAST=YES and provide SOLANA_PRIVATE_KEY env.');
})().catch(e => { console.error('preflight error:', e.message); process.exit(1); });
