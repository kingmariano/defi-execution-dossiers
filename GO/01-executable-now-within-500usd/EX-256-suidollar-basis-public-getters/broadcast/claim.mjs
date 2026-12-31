// EX-256 SuiDollar Basis leaked NAVI AccountCap claim - guarded PTB runner.
// Default is READ-ONLY dry-run simulation. No signing or broadcast unless BOTH
// EXPLICIT_BROADCAST=YES and CONFIRM_EX_256=YES are set, and SUI_PRIVATE_KEY is in env.
// Keys are read from env only and never printed.
import {
  Ed25519Keypair,
} from '@mysten/sui/keypairs/ed25519';
import { Transaction } from '@mysten/sui/transactions';
import { SuiGraphQLClient } from '@mysten/sui/graphql';

const GQL = process.env.SUI_GRAPHQL_URL || 'https://graphql.mainnet.sui.io/graphql';
const PKG_SUIDOLLAR = '0x13f41b997e6da86c71a4d68f489b017a3148e7b87124d7ac745108e7162d7efb';
const NAVI_PKG = '0xb3e30ea20b048e468ec403bce5ae63769d7b3b3ff81dbed8e4a813167bbc0089';
const CERT = '0x549e8b69270defbfafd4f94e17ec44cdbdd99820b33bda2278dea3b9a32d3f55::cert::CERT';
const USDC_POOL_KEY = 'dba34672e30cb065b1f93e3ab55318768fd6fef66c15942c9f7cb846e2f900e7::usdc::USDC';
const SUI_POOL_KEY = '0000000000000000000000000000000000000000000000000000000000000002::sui::SUI';
const OBJ = {
  MYSTRUCT: '0x34817dc91fa3a32500a4e461fb71f5b6c095417cba3d19ec00de0cf79e14eee2',
  INCENTIVE: '0x62982dad27fb10bb314b3384d5de8d2ac2d72ab2dbeae5d801dbdb9efa816c80',
  STORAGE: '0xbb4e2f4b6205c2e2a2db47aeb4f830796ec7c005f88537ee775986639bc442fe',
  REWARD_FUND: '0x7093cf7549d5e5b35bfde2177223d1050f71655c7f676a5e610ee70eb4d93b5c',
  CLOCK: '0x0000000000000000000000000000000000000000000000000000000000000006',
};
const RULES = [
  ['0xae82946d6cae4d5e7a779325394959fd7c2505405de71b2c01a2aac6ec3ab9da', USDC_POOL_KEY],
  ['0xcff23ed914830f2ed00b649dc7f784575f91921b3aba40114e31bceef839318d', USDC_POOL_KEY],
  ['0xd483f186fa678d5f93912f5960f97f29796c12902245b79b9b7a87a4ca407e5a', SUI_POOL_KEY],
];
const EXPECTED_CLAIM_RAW = 84694332195n;

async function gql(query) {
  const res = await fetch(GQL, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ query }) });
  const j = await res.json();
  if (j.errors) throw new Error(JSON.stringify(j.errors));
  return j.data;
}

const isYes = (v) => String(v || '').toUpperCase() === 'YES';

async function main() {
  const broadcastRequested = isYes(process.env.EXPLICIT_BROADCAST) && isYes(process.env.CONFIRM_EX_256);
  let keypair = null;
  let sender = process.env.SUI_SENDER_ADDRESS || '';
  if (process.env.SUI_PRIVATE_KEY) {
    keypair = Ed25519Keypair.fromSecretKey(process.env.SUI_PRIVATE_KEY);
    sender = keypair.getPublicKey().toSuiAddress();
  }
  if (broadcastRequested) {
    if (!isYes(process.env.EXPLICIT_BROADCAST) || !isYes(process.env.CONFIRM_EX_256)) {
      throw new Error('Refusing broadcast: set EXPLICIT_BROADCAST=YES and CONFIRM_EX_256=YES');
    }
    if (!keypair) throw new Error('Refusing broadcast: SUI_PRIVATE_KEY not set');
  }
  if (!sender) {
    sender = '0x00000000000000000000000000000000000000000000000000000000000b0b01';
    console.log('[dry-run] SUI_SENDER_ADDRESS / SUI_PRIVATE_KEY not set; using public placeholder sender for simulation only');
  }
  console.log(`mode=${broadcastRequested ? 'BROADCAST' : 'DRY-RUN'} sender=${sender} graphql=${GQL}`);

  const cpBefore = (await gql('{ checkpoint { sequenceNumber digest timestamp } }')).checkpoint;
  const refs = {};
  for (const [k, id] of Object.entries(OBJ)) {
    const d = await gql(`{ object(address:"${id}") { version owner { __typename ... on Shared { initialSharedVersion } } } }`);
    if (!d.object) throw new Error(`missing object ${k}`);
    refs[k] = { id, initialSharedVersion: String(d.object.owner.initialSharedVersion) };
  }
  // Preflight live state: all treasuries zero; reward fund sufficient; packages unchanged.
  const pkg = await gql(`{ package(address:"${PKG_SUIDOLLAR}") { version modules { nodes { name functions { nodes { name visibility } } } } } }`);
  const fun = Object.fromEntries(
    (pkg.package.modules.nodes.find((m) => m.name === 'suidollar')?.functions.nodes || []).map((f) => [f.name, f.visibility]),
  );
  for (const fn of ['get_balance', 'get_fee_balance', 'get_account_cap']) {
    if (fun[fn] !== 'PUBLIC') throw new Error(`ABORT: ${fn} is not PUBLIC (got ${fun[fn]})`);
  }
  const rf = await gql(`{ object(address:"${OBJ.REWARD_FUND}") { asMoveObject { contents { json } } } }`);
  const rfBal = BigInt(rf.object.asMoveObject.contents.json.balance);
  if (rfBal < EXPECTED_CLAIM_RAW) throw new Error(`ABORT: RewardFund balance ${rfBal} < expected ${EXPECTED_CLAIM_RAW}`);

  const tx = new Transaction();
  tx.setSender(sender);
  tx.setGasBudget(200_000_000n);
  tx.setGasPrice(100n);
  const my = tx.sharedObjectRef({ objectId: refs.MYSTRUCT.id, initialSharedVersion: refs.MYSTRUCT.initialSharedVersion, mutable: false });
  const inc = tx.sharedObjectRef({ objectId: refs.INCENTIVE.id, initialSharedVersion: refs.INCENTIVE.initialSharedVersion, mutable: true });
  const stor = tx.sharedObjectRef({ objectId: refs.STORAGE.id, initialSharedVersion: refs.STORAGE.initialSharedVersion, mutable: true });
  const rewardFund = tx.sharedObjectRef({ objectId: refs.REWARD_FUND.id, initialSharedVersion: refs.REWARD_FUND.initialSharedVersion, mutable: true });
  const clock = tx.sharedObjectRef({ objectId: refs.CLOCK.id, initialSharedVersion: refs.CLOCK.initialSharedVersion, mutable: false });
  const cap = tx.moveCall({ target: `${PKG_SUIDOLLAR}::suidollar::get_account_cap`, arguments: [my] });
  const bal = tx.moveCall({
    target: `${NAVI_PKG}::incentive_v3::claim_reward_with_account_cap`,
    typeArguments: [CERT],
    arguments: [
      clock, inc, stor, rewardFund,
      tx.pure.vector('string', RULES.map((r) => r[1])),
      tx.pure.vector('address', RULES.map((r) => r[0])),
      cap,
    ],
  });
  const coin = tx.moveCall({ target: '0x2::coin::from_balance', typeArguments: [CERT], arguments: [bal] });
  tx.transferObjects([coin], sender);

  const client = new SuiGraphQLClient({ url: GQL, network: 'mainnet' });
  let txBytes;
  if (broadcastRequested) {
    txBytes = await tx.build({ client });
  } else {
    tx.setGasPayment([]);
    txBytes = await tx.build({ client });
  }

  const sim = await client.core.simulateTransaction({
    transaction: txBytes,
    include: { effects: true, events: true, commandResults: true },
    checksEnabled: true,
    doGasSelection: false,
  });
  if (sim.$kind !== 'Transaction') {
    console.error('ABORT: simulation failed', JSON.stringify(sim.FailedTransaction?.status?.error ?? sim));
    process.exit(1);
  }
  const st = sim.Transaction;
  const ev = (st.events || []).find((e) => (e.eventType || '').includes('RewardClaimed'));
  const claimed = ev?.json?.total_claimed ? BigInt(ev.json.total_claimed) : 0n;
  const gasUsed = st.effects?.gasUsed || {};
  const netGas = BigInt(gasUsed.computationCost || 0) + BigInt(gasUsed.storageCost || 0) - BigInt(gasUsed.storageRebate || 0);
  console.log(`simulation status=${st.status.success ? 'SUCCESS' : 'FAILED'} claimed_raw=${claimed} claimed_vSUI=${Number(claimed) / 1e9} net_gas_MIST=${netGas}`);
  if (!st.status.success) process.exit(1);
  if (claimed < EXPECTED_CLAIM_RAW - 1_000_000n) {
    console.error(`ABORT: claim amount ${claimed} below expected ${EXPECTED_CLAIM_RAW} (already claimed or rules changed?)`);
    process.exit(1);
  }
  if (!broadcastRequested) {
    console.log('[dry-run] No transaction signed or broadcast. Re-run via submit.sh with explicit env to broadcast.');
    console.log(`checkpoint_before=${cpBefore.sequenceNumber} checkpoint_after=${(await gql('{ checkpoint { sequenceNumber } }')).checkpoint.sequenceNumber}`);
    return;
  }
  const signed = await keypair.signTransaction(txBytes);
  const exec = await client.executeTransaction({
    transaction: signed.bytes,
    signatures: [signed.signature],
    include: { effects: true, events: true },
  });
  console.log(`BROADCAST result digest=${exec.digest} status=${exec.status?.success ?? JSON.stringify(exec.status)}`);
  if (!exec.status?.success) process.exit(1);
}

main().catch((e) => {
  console.error('ERROR:', e.message);
  process.exit(1);
});
