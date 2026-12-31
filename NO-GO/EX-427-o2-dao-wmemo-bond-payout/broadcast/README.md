# EX-427 broadcast package — O2 DAO wMEMO bond (Avalanche C-Chain 43114)

**Verdict: NO-GO.** This package is complete and reproducible for audit, but do **not** execute it:
gross max is ~$0.52 (0.09147 AVAX), net after 25 gwei gas is ~$0.35, and an ETH→AVAX bridge from
the Ethereum treasury alone costs ~$0.44 (LI.FI quote, 0.01 ETH). The only reason it is here is to
make the path auditable.

## Addresses / chain

- Chain: Avalanche C-Chain, chainId **43114** (gas token AVAX), fresh pinned block **104491246**
  (hash `0xdaa572f8163bf6f682d78a9492a0f05cebec3857c8d30b59dc1fef83a903219e`, ts `1798676556`).
- Bond (OTWOwMEMOBondDepositoryAdjustedPayout): `0x350c5aEe79679E239f670ca1A5E695C78329979b`
- TreasuryV2: `0x10C12B7322Ac2c5a26bD9929ABc6e6b7997570ba`
- OTWO (9 dec): `0xAA2439DBAd718c9329a5893A51a708C015F76346`
- wMEMO (18 dec): `0x0da67235dD5787D67955420C84ca1cEcd4E5Bb3b`
- gOHM (18 dec): `0x321E7092a180BB43555132ec53AaA65a5bF84251`
- WAVAX: `0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7`
- Trader Joe Router: `0x60aE616a2155Ee3d9A68541Ba4544862310933d4`
- OTWO/gOHM pair `0x7bc2561d69b56fae9760df394a9fa9202c5f1f11`; gOHM/WAVAX pair `0xb674f93952f02f2538214d4572aa47f262e990ff`.

## Files

- `script/O2Ops.s.sol` — Foundry script; `ACTION=DEPOSIT` (buy exact 212,927,000,000,000 raw wMEMO
  with AVAX, approve, deposit) or `ACTION=REDEEM` (after 432,000 s vesting: redeem, OTWO→gOHM→WAVAX,
  unwrap). Reads `PRIVATE_KEY` from env via `vm.envUint`, uses `vm.startBroadcast(pk)`.
- `run.sh` — guarded runner; **default dry-run simulation** (no `--broadcast`); refuses broadcast
  without `CONFIRM_BROADCAST=I_UNDERSTAND_EX427_IS_NO_GO`.
- `submit.sh` — generic single-tx guarded submitter for the template calls.
- `unsigned_txs.json` — unsigned transaction templates (never signed by agent; placeholder
  `0x000...bEEF` and deadlines must be replaced; generated at fresh pin).
- `foundry.toml` — solc 0.8.26, output/cache directed to `/tmp` (no out/cache in package).

## Exact commands (copy-paste; env var names only)

```bash
export RPC_URL="<Avalanche C-Chain RPC URL>"
export PRIVATE_KEY="<operator key from env/keystore>"   # never put in files/history
cd execution-campaign/reports/EX-427-o2-dao-wmemo-bond-payout/broadcast

# 1) Dry-run DEPOSIT on pinned fork (local SIM_FUND=1 only; no signing/broadcast)
ACTION=DEPOSIT bash run.sh

# 2) Dry-run REDEEM after vesting (optional local warp to Jan 5 2027)
ACTION=REDEEM SIM_WARP_TS=1799108557 bash run.sh

# 3) Only if you explicitly accept NO-GO: live broadcast (not recommended)
BROADCAST=yes CONFIRM_BROADCAST=I_UNDERSTAND_EX427_IS_NO_GO ACTION=DEPOSIT bash run.sh
# After 5 days (lastTime+432001):
BROADCAST=yes CONFIRM_BROADCAST=I_UNDERSTAND_EX427_IS_NO_GO ACTION=REDEEM bash run.sh
```

Dry-run evidence: `evidence/broadcast_dryrun_o2.log` (exit 0; trace shows payout 851,708, excess
851,710→2). Fresh fork test: `evidence/fork/fork_test.log` (3 passed).

## Expected output (fresh pin 104491246)

- Deposit: buys `212,927,000,000,000` raw wMEMO for fresh quote `492,323,571,558,795` wei AVAX;
  `deposit(..., maxPrice=2500, ...)` returns payout **851,708 raw OTWO**; `excessReserves` drops
  `851,710 → 2`.
- Warp 432,001 s; `redeem` returns 851,708 raw OTWO; swaps yield
  `144,547,635,731,972` raw gOHM then `91,960,007,171,885,377` wei WAVAX; unwrap AVAX.
- Pre-gas profit: **0.091467683600326582 AVAX** (~$0.515 at on-chain WAVAX/USDC $5.6289).
  Gas ~1,151,022 total at 20.35 gwei = 0.02340 AVAX; net ~0.06807 AVAX (~$0.383); at 25 gwei net
  ~0.06272 AVAX (~$0.353). Break-even gas ~79.5 gwei. Bridge ETH→AVAX is ~$0.44, > gross.

## Preflight / abort conditions

- Abort if chainId != 43114, `isRewardManager(0x350c5a)==false`, `excessReserves() < 851708`,
  `payoutFor(212927) != 851708`, `bondPrice() != 2500`, or `attacker.balance < getAmountsIn`.
- Abort REDEEM if `payout==0` or `lastTime + vesting > block.timestamp`.
- Abort if another actor drained excess first (deposit would revert `mintRewards`).
- Explorer: https://snowtrace.io/address/0x350c5aEe79679E239f670ca1A5E695C78329979b

## Private mempool / ordering

No documented Flashbots Protect or MEV Blocker bundle relay exists on Avalanche C-Chain. Submit via
your own/dedicated node or a private RPC endpoint (`PRIVATE_RPC_URL`, not stored here) and keep the
deposit in a single atomic transaction. A copycat watching the public mempool could front-run by
draining the 851,710 excess first; with max value ~$0.5 this is not economically worth defending
for, and the verdict is NO-GO.

## Rollback / exit plan

- If deposit reverts, no state change; sell unused wMEMO back to AVAX or keep dust.
- If deposit succeeds, bondInfo[operator].payout=851708 cannot be cancelled; wait 432000 s and
  call REDEEM. If the OTWO/gOHM or gOHM/WAVAX pair is drained/changed, swap OTWO via another route
  or hold (OTWO self-held liquidity is unrelated; no guarantee). Loss bounded by ~0.0005 AVAX
  purchase + gas (~$0.13).
