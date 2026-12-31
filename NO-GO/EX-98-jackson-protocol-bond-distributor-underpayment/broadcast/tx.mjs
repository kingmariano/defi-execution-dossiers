// EX-98 Jackson Protocol legacy b54d distributor zero-payment mint (NO-GO; no realizable exit).
// Default: read-only live preflight + simulateTransaction (no key, no signing, no broadcast).
// --broadcast requires CONFIRM_BROADCAST=YES and SUI_PRIVATE_KEY in env; key is never logged.
import { SuiGraphQLClient } from '@mysten/sui/graphql';
import { Transaction } from '@mysten/sui/transactions';
import { Ed25519Keypair } from '@mysten/sui/keypairs/ed25519';
import { decodeSuiPrivateKey } from '@mysten/sui/cryptography';

const GRAPHQL_URL = process.env.SUI_GRAPHQL_URL || 'https://graphql.mainnet.sui.io/graphql';
const PACKAGE = '0xb54d7ab51ddc039aad8d603834543324a84f86e20e212de9d2c167986a864fd5';
const SYS = '0x8093842e5e27854915e5bf02140739c0d997cef1a130219f09a21e1c415ca1d8';
const DIST = '0x6c0442fd62b015ee92d6afdefcf2657699beec0b2a1778a9d69156c2fe889f43';
const COIN = '0x0000000000000000000000000000000000000000000000000000000000000002::sui::SUI';
const CLIENT = new SuiGraphQLClient({ url: GRAPHQL_URL, network: 'mainnet' });
const broadcast = process.argv.includes('--broadcast');

async function gql(query, variables) {
  const res = await fetch(GRAPHQL_URL, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ query, variables }) });
  const json = await res.json();
  if (json.errors) throw new Error(JSON.stringify(json.errors));
  return json.data;
}

async function main() {
  const cp = (await gql('{ checkpoint { sequenceNumber timestamp digest } }')).checkpoint;
  const obj = (await gql(`query($id:String!){ object(address:$id){ version digest asMoveObject{ contents{ json type { repr } } } } }`, { id: DIST })).object;
  const j = obj.asMoveObject.contents.json;
  console.log(JSON.stringify({ stage: 'preflight', checkpoint: cp, distributor: DIST, version: obj.version, coin_value: j.coin_value, max_create: j.max_create, counter: j.counter, is_active: j.is_active, is_redeem_open: j.is_redeem_open, note: 'realizable exit value $0; legacy package sends no token on redeem' }, null, 1));
  if (j.is_active !== true) throw new Error('ABORT: distributor is_active=false');
  const jt = String(j.coin_type).startsWith('0x') ? String(j.coin_type) : '0x' + String(j.coin_type);
  if (jt !== COIN) throw new Error('ABORT: coin_type changed');
  if (BigInt(j.counter) >= BigInt(j.max_create)) throw new Error('ABORT: distributor sold out');
  if (j.is_redeem_open === true) console.log('WARNING: is_redeem_open changed; re-evaluate economics (still no token payout in redeem_bond).');

  let sender = process.env.SUI_ADDRESS;
  let signer;
  if (broadcast) {
    if (process.env.CONFIRM_BROADCAST !== 'YES') throw new Error('Refusing broadcast: set CONFIRM_BROADCAST=YES');
    if (!process.env.SUI_PRIVATE_KEY) throw new Error('Refusing broadcast: export SUI_PRIVATE_KEY (bech32 suiprivkey1...)');
    const decoded = decodeSuiPrivateKey(process.env.SUI_PRIVATE_KEY);
    signer = Ed25519Keypair.fromSecretKey(decoded.secretKey);
    sender = signer.getPublicKey().toSuiAddress();
  }
  if (!sender) throw new Error('Set SUI_ADDRESS for dry-run (or SUI_PRIVATE_KEY + CONFIRM_BROADCAST=YES for broadcast)');
  const tx = new Transaction();
  tx.setSender(sender);
  const zero = tx.moveCall({ target: '0x2::coin::zero', typeArguments: [COIN], arguments: [] });
  tx.moveCall({ target: `${PACKAGE}::distributor::create_bond`, typeArguments: [COIN], arguments: [tx.object(SYS), tx.object(DIST), zero] });

  if (broadcast) {
    const r = await CLIENT.signAndExecuteTransaction({ transaction: tx, signer, include: { effects: true, events: true, balanceChanges: true } });
    console.log(JSON.stringify({ stage: 'broadcast', digest: r.digest, result: r, warning: 'NO-GO: minted legacy JacksonBond has $0 observable exit; do not repeat/pay rent expecting profit.' }, null, 1));
  } else {
    const r = await CLIENT.simulateTransaction({ transaction: tx, checksEnabled: true, doGasSelection: false, include: { effects: true, balanceChanges: true, events: true } });
    if (r.$kind === 'Transaction') {
      const t = r.Transaction;
      console.log(JSON.stringify({ stage: 'simulate', status: 'success', events: (t.events || []).map(e => e.json || e), balanceChanges: t.balanceChanges, expected: 'BondCreated amount "0"; gas ~0.00821 SUI ($0.0047)' }, null, 1));
    } else {
      console.log(JSON.stringify({ stage: 'simulate', status: 'failed', error: r.FailedTransaction?.status?.error || r }, null, 1));
      process.exit(1);
    }
  }
}
main().catch(e => { console.error('ABORT:', e.message || e); process.exit(1); });
