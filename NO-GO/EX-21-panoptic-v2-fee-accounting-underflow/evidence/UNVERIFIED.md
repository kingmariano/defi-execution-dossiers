# EX-21 UNVERIFIED items and exact blockers

- **Holder-only inversion state (UNVERIFIED):** We did not enumerate private ownership of all 39
  value-bearing pool positions or test whether a specific existing owner can recreate the historical
  dust-swap/direct-SFPM-poke fee inversion on their own short leg at block 26682350. That path is
  **holder-only** (`_updateSettlementPostBurn` only credits short legs when `msg.sender == owner`;
  positions are internal `s_positionBalance[owner][tokenId]` balances with no transfer function), so
  it is not an unprivileged extraction path and cannot flip this NO-GO. Exact blocker: no owner key
  or callable vault settlement path controlled by an unprivileged actor.
- **Guardian unlock schedule (UNVERIFIED / unscheduled):** `RiskEngineV2.unlockPool` is
  `onlyGuardian`. The guardian's identity and any planned unlock date were not disclosed on-chain in
  a permissionless way; no unlock transaction has occurred through pinned block 26682350. This is a
  privileged future event, not a measurable maturity date.
- **Current per-leg inverted snapshot (UNVERIFIED):** The historical tx proves the unchecked
  subtraction can pay out when fee state is inverted. Our fork settlement of the live C084 5-leg
  position under lock succeeded but **debited** 2.693203 USDC and 0.000553309 WETH of premium; it
  did not reproduce a positive underflow at current state. We did not attempt the full historical
  dust-swap/poke sequence against an owned leg because no unprivileged actor owns one under lock.
- **Historical incident details (partially verified):** Tx `0x374992939e993607f34e942c1ff30ac543eeb797d0524e73b6825ada5e2bc45d`
  receipt status=1, block 26660515, gasUsed 7,260,385 verified live; reported ~$404.5K loss is taken
  from public incident/dossier references, not recomputed from decoded internal transfers.
- **No other blockers:** Deployed implementation code hash, beacon implementation, safeMode=3,
  CT0/CT1 balances, fresh-sender zero positions and revert behaviour were verified on-chain and on a
  pinned fork at block 26682350.
