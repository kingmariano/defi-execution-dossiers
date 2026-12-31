# Source / deployed-code notes (EX-344)

- Deployed contract: `neutron19q93n64nyet24ynvw04qjqmejffkmyxakdvl08sf3n3yeyr92lrs2makhx`
  label `eclipsefi:stakingv2`, code_id 3076, admin `neutron1j7r0ue62h09slygqljs7k9v8sfurjvge3tl7wywvqgf6alafmkfs8lpc2h`.
- Live code sha256 `F9039F712F211439876069BF486622E5207DD2C1E410B9F8303D7AF3960D3B25` (575,424 bytes); wasm
  strings contain `eclipsepad-staking` and `3.5.0` at offsets 549,996 / 550,014 and `try_unlock` at 549,074.
- Public repository `https://github.com/EclipsePad/equinox-contracts` master commit `7f94b965cf88aa79317816e9e44e337419ab7987`
  packages/eclipsepad-staking (Cargo version 3.2.0) contains the same `try_unlock` structure:
  - `try_unlock` computes `vaults.retain(|x| x.creation_date != bonded_vault_creation_date)` for `LOCKED_FUNDS`,
  - but then computes `let locking_rewards_per_tier = math::calc_locking_rewards_per_tier(&locker_info.vaults, ...)`
    from the ORIGINAL `locker_info.vaults` (including the bonded tier-4 vault),
  - and if `bonded_vault_creation_date != 0`, re-saves `LOCKER_INFO[TIER_4] = vec![bonded_vault]`, preserving the
    bonded vault's `accumulated_rewards`/`claim_date`. Thus every `Unlock {}` re-pays the same lock rewards.
- Deployed 3.5.0 behavior confirmed live (REST `/cosmos/tx/v1beta1/simulate`, dummy sig, no broadcast):
  - top bonded account `neutron15fhr...wh0j` 1/3/10 Unlock calls pay 113,076,973,829 / 341,809,332,755 /
    1,142,372,588,996 base ECLIP; calls 2..10 each 114,366,179,463 (same wei) with penalty 0;
  - fresh account `neutron10l40...myew` (regular tier-4, not bonded) simulated stake(100 ECLIP)+lock tier4+bond+3x Unlock
    succeeds: try_bond amount 33,621,625,734 base; each Unlock pays 3,375,079,434 base ECLIP, penalty 0.
  - negative controls: same-tx fresh stake+lock+bond+unlock fails at msg 3 `invalid coins` (zero payout);
    unlock without locker fails `It's required to lock before unlocking!`;
    bond_for from non-whitelisted sender fails `Sender does not have access permissions!`.
- EXTRA live finding (deployed 3.5.0 vs 3.2.0 public source): `decreasing_rewards_date` is stale at 1765182275
  (2025-12-08) while block time is 2026-12-30; `query_time_until_decreasing_rewards` panics subtract overflow.
  Each execute that reaches `update_eclip_per_second` decays `eclip_per_second` 1% and advances date 7d while date<block_time,
  so 56 calls take 54,612 -> 31,087 base/s (0.569x). The exploit remains live; payout floor uses 31,087 base/s.
