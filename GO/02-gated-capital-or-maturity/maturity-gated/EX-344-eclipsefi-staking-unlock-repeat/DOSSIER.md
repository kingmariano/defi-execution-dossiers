# EclipseFi — `unlock {}` repeatedly pays preserved bonded tier-4 vault rewards from pooled ECLIP

**Slug:** `eclipsefi` · **Queue rank:** 2317 · **Wave:** 47 · **Agent:** 10
**Track:** Launchpad · **Chain:** Neutron (`neutron-1`)
**Verdict:** `EXTRACTABLE` · **Confidence:** `HIGH`
**Pinned state:** Neutron block **62795209** (simulation evidence at **62795215**); no mainnet broadcast
**Dossier ID:** eclipsefi-staking-unlock-repeat

## Protocol and target contract

- **Vulnerable contract (`eclipsepad-staking` v3.5.0, cw2 name `eclipsepad-staking`):**
  `neutron19q93n64nyet24ynvw04qjqmejffkmyxakdvl08sf3n3yeyr92lrs2makhx`
  — CosmWasm **code_id 3076**, deployed wasm sha256
  `F9039F712F211439876069BF486622E5207DD2C1E410B9F8303D7AF3960D3B25`.
- **Staking token (ECLIP):** `factory/neutron10sr06r3qkhn7xzpw3339wuj77hu06mzna6uht0/eclip`.
- **Live custody at pin:** contract ECLIP balance **31,607,212.245590 ECLIP**
  (`31,607,212,245,590` base units), of which internal principal is
  **30,422,016.788924 ECLIP** (`30,422,016,788,924`) and reward surplus is
  **1,185,195.456666 ECLIP** (`1,185,195,456,666`).
- **Top bonded-vault account:** `neutron15fhr3305rajmmt8g48h9hnnnxt9qm4az2jwh0j`
  with bonded tier-4 vault amount **854,253.485347 ECLIP** (`854,253,485,347`)
  and accumulated rewards **49,641.951661 ECLIP** (`49,641,951,661`).
- **Lineage:** 117 live contract instances across 31 code_ids enumerated via Neutron
  LCD code→contract queries; full address set in
  `research/campaigns/remaining-defi-categories/addresses/eclipsefi.json`.

## Bug

`ExecuteMsg::Unlock {}` executes `try_unlock`, which calls
`calc_locking_rewards_per_tier(&locker_info.vaults, ...)`. That calculation includes
the **bonded tier-4 vault**. When the locker is re-saved, `LOCKER_INFO[TIER_4]` is
preserved with its original bonded vault and its original
`accumulated_rewards`/`claim_date` fields rather than being cleared or consumed.
Consequently, every subsequent `Unlock {}` call re-includes the same bonded rewards
in `amount_to_withdraw`, and the contract pays them out again from its pooled ECLIP
balance via `BankMsg::Send`.

Attack flow:

1. Acquire an account with a bonded tier-4 vault and nonzero accrued locking rewards
   (permissionless path: `Stake` → `Lock` tier 4 → `Bond`; existing bonded-vault
   holders already qualify). Only capital/time lockup is required — no admin role.
2. Call `Unlock {}` repeatedly. Each call pays the preserved bonded vault rewards
   again while leaving the bonded vault state in place.
3. Continue until the reward surplus is exhausted; further calls draw from pooled
   principal (30,422,016.788924 ECLIP) up to the contract's ECLIP balance.

Root cause was confirmed against the public EclipsePad/equinox-contracts master
(v3.2.0) staking source and against live deployed 3.5.0 wasm/state via chain
simulation.

## Proof / reproduction

- **Script:**
  `research/campaigns/remaining-defi-categories/waves/wave_47/work/eclipsefi/poc/simulate_unlock_repeat.py`
- **Evidence:**
  `research/campaigns/remaining-defi-categories/waves/wave_47/work/eclipsefi/evidence/poc_unlock_repeat.json`
- **Method:** read-only Neutron REST `/cosmos/tx/v1beta1/simulate` with 1, 3, and 10
  `Unlock {}` messages from unprivileged bonded-vault accounts at block 62795215;
  no private keys, no broadcast; HTTP 200 transfer events recorded.

Observed per-call payouts to the top unprivileged bonded-vault account:

| Call | ECLIP paid (base units) | ECLIP |
|---:|---:|---:|
| 1 | `113,453,314,793` | 113,453.314793 |
| 2 | `114,748,362,571` | 114,748.362571 |
| 3+ | `114,106,743,202` | 114,106.743202 |

- **10 calls in one transaction:** `1,141,055,622,980` base units =
  **1,141,055.622980 ECLIP**, gas `7,017,304`, approximated net **$1,212** at
  report pricing (contract holds ~$33.6k total ECLIP).
- The 10-call payout sits inside the 1,185,195.456666 ECLIP reward surplus; further
  calls continue paying from the 30,422,016.788924 ECLIP principal.

## Realisation gate

Requires an account with a bonded tier-4 vault and nonzero accrued locking rewards;
this is permissionless to create via `Stake -> Lock tier 4 -> Bond`, or any existing
bonded-vault holder qualifies. No privileged admin/owner role is needed; the gate is
a capital/time lockup (and existing-vault state), so the finding is classified as
**conditional** in the campaign index.

## Secondary non-extractive observations

- `QueryTimeUntilDecreasingRewards` panics with subtract overflow.
- `lp_staking::unstake` lacks the commented-out lockdrop caller restriction (affects
  own principal only; no third-party value extraction).
- Presale/vesting live probes found no value extraction.

## Fix

When unlocking, clear or consume the bonded tier-4 vault's reward state before
re-saving `LOCKER_INFO`, or exclude already-bonded vaults from
`calc_locking_rewards_per_tier` on subsequent unlocks; compute withdrawable rewards
from an accounting field that is decremented when paid.

## Falsifier

A second `Unlock {}` in the same state that reverts with zero withdrawable, or pays 0
for the bonded vault (i.e. the contract excludes the bonded vault from
`calc_locking_rewards_per_tier` and/or resets its `accumulated_rewards`/`claim_date`),
would overturn this finding. Live simulation at block 62795215 returned HTTP 200 and
transferred 113,453 / 114,748 / 114,106 ECLIP on consecutive calls, so the verdict is
overturned only if the deployed 3.5.0 code or state changes.
