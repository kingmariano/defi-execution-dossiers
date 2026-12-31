# EX-63 UNVERIFIED blockers

1. **Future keeper trigger / live profitability (UNVERIFIED).** At pinned Base block
   73555606 (and latest cross-check 73563656), vault position 8476370 is IN RANGE
   (tick -60382 / -60386 vs range [-60900, -59900)), `outOfRangeSince == 0`;
   `executeKeeperAction(8476370, 1, ...)` from an authorized keeper reverts
   `NotOutOfRange()` and action 2 reverts `NotTracking()`; attacker reverts `NotKeeper()`.
   A future out-of-range price move, keeper action 1, 18000 s delay, and keeper action 2
   is required. Exact future pool state/profit is UNVERIFIED because no such trigger is
   currently eligible and no keeper key is available (and must never be used).
2. **Keeper ordering mechanism (UNVERIFIED).** Whether Quantum Pools' keeper submits
   action-2 transactions via public Base orderflow/private builder/sequencer bundle is
   off-chain and not observable from the pinned state. Practical sandwich ordering around
   an authorized keeper tx cannot be guaranteed; Base has no public pending-tx mempool.
3. **Sibling vault profitability (UNVERIFIED).** Four live vaults hold active positions
   (Base 0x9597 6, Base 0x0e8a 5, Base 0xeBdfa 1, RH 0x5433 4, RH 0xd3AA 36, BSC 0x9597 1)
   but only the Base Aero vault was fork-tested; other venues/pools were not individually
   optimized and need authorized keeper action 2.
4. **Direct Base source fetch (UNVERIFIED via Blockscout).** Direct Blockscout API reads
   for 0xeBdfa... were Cloudflare-blocked during this session; deployed runtime
   keccak/sha256/size match the pinned vault and Etherscan v2 verified source for the
   matching RH Aero vault 0x4308... was used for code-logic confirmation.
5. **Gauge accrued AERO emissions (UNVERIFIED live amount).** Dossier recorded ~19.18 AERO
   pending at its cross-check; this session did not re-read gauge earned rewards and they
   are not required for the sandwich path.
