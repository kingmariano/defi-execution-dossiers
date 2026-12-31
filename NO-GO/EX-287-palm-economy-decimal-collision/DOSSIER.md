# Palm Economy — EXTRACTABLE: decimal-concatenation collision in staking Merkle leaf lets forged stake state withdraw arbitrary pool PALM

- **Campaign / wave:** remaining-defi-categories, wave 39, agent 7
- **Slug:** `palm-economy` (Palm Economy, Farm, farm-leverage track)
- **Chain:** Cardano mainnet (single chain)
- **Pinned snapshot:** tip block 14386449 (slot 206868013, hash `9474516e9f0d53e5d6f8a08a4efd95cdfab38b093f2011806118131bdd7a770f`); latest protocol state change block 14386104 (tx `e1fdaa0cce5d9559e1aa5af7a098fdaff0abf57fb85c9e5a86d25bc905a714a5`)
- **Status:** positive; on-chain exploited at block 14384875 (tx `90177bafbace1b7a430c7e6487ca9ddfec528ad74a724f41901a3821c7d4db4a`). Admin has since set the staking datum guard credential to `Script(0x00..00)` (block 14386104), which freezes user stake/unstake/claim actions while the immutable vulnerable validator remains deployed. See "Current state / residual risk" below.
- **No EX number assigned** (parent assigns campaign EX IDs).

## Protocol and value-bearing deployments

DefiLlama adapter `projects/palm-economy/index.js` counts only the PALM balance at the staking script address `addr1wxu6gpdsy6xv5c5r9s9t3ngyh0svvn8lqgfajwgxpry3slg86ahe3` (script hash `b9a405b0268cca62832c0ab8cd04bbe0c64cff0213d9390608c9187d`, PlutusV3, 14,524 bytes). Full discovery (see `addresses/palm-economy.json`) found the whole script family, all deployed in block 11734765 (2025-04-14T11:42:30Z) from wallet `addr1q9k6zsa9e29t80g7dph0l3tdkc75klmr50wecnlxfeel46wrw2mcsaxv8fqlxptr4ntaaeefauu5tel8ekx9dn42l4jqg0x264` (credential `6da143a5ca8ab3bd1e686effc56db63d4b7f63a3dd9c4fe64e73fae9`):

| Role | Script hash | Script address / holder | Live value (pinned) |
|---|---|---|---|
| **Staking state validator (vulnerable)** | `b9a405b0…9187d` | `addr1wxu6gpdsy6xv5c5r9s9t3ngyh0svvn8lqgfajwgxpry3slg86ahe3` | UTxO `e1fdaa…:0`: 5 ADA + `palm_staking_singleton` + **147,023,327.969614 PALM** |
| **Proxy guard / guard-token policy** | `219ad85c…d0de690` | `addr1wyse4kzukl9nqreax909hprfmcz6u70gzdwrrrgap5x7dyqsep6cs` | 282 UTxOs + 282 guard tokens + **5,013,897.874395 PALM** |
| **Reward release validator / reward singleton policy** | `d257f3eb…b996b3f` | `addr1w8f90ultpgajay3xur4s7n2h47c93kj8wsdl5dqw4wvkk0c2uqhqv` | UTxO `f8835d9d…:0`: 2 ADA + `palm_reward_release_singleton` + **222,045,657 PALM** |
| **Emissions vault validator** | `5145396c…2fbc7c` | `addr1w9g52wtvdumkar397syhgjl2cr75gaqqy0xc5evv2ghmclqftcazn` | UTxO `f8835d9d…:1`: 2.17655 ADA + `palm_emissions_singleton` + **17,320,812,135 PALM** |
| **Multisig validator / multisig singleton policy** | `88633994…1efc67` | `addr1wxyxxwv57mm3da9y4rslf2u356ygkx6vg99vfdhfjy80cecmjrp7k` | 6 UTxOs, 149.863010 ADA + `palm_multisig_singleton` (2-of-5 owners) |
| Staking singleton policy | `3e8580b9…0fed7e` | — | no UTxO |
| Emissions singleton policy | `9a6a8e8c…5e065` | — | no UTxO |
| PALM token policy (native timelock) | `b7c5cd55…8eaf4d` | — | 50,000,000,000 PALM supply (minted once tx `a1f424b2…872a`) |

Related legacy token NPALM (`b5a51cf4…ae6c22`, native timelock, 50B supply) is not referenced by the staking/reward/emissions validators and is not held by protocol scripts; it is recorded in the address file as peripheral.

## Bug

The staking validator keeps per-user stake state `(stake_amount, reward_debt)` in a Merkle map whose root is stored in staking datum field `f5` (`bytes` 32). User transactions supply:
- `redeemer.fields[1]` = current user state map `{ pkh -> (amount, reward_debt) }`,
- `redeemer.fields[2]` = deposit amount map for stake actions,
- `redeemer.fields[3]` and `[4]` = Merkle proof data (identical sibling path for old/new leaf).

The leaf hash/serialization for a user state is **ambiguous**: the validator serializes the two integers by concatenating their decimal digit strings without a delimiter (observed directly via collision behaviour; see PoC). Therefore two distinct `(amount, reward_debt)` pairs with the same decimal digit string hash to the **same Merkle leaf**, and the same proof verifies both.

The real user `7eb06d749190aa55674273c5c551c89b3d6f6b52a931a33006bf9c37` had state
`(amount = 254,746,443, reward_debt = 95,194,083)` = `254.746443 PALM` staked.
Concatenation: `"254746443" + "95194083" = "25474644395194083"`.

The attacker submitted action `C1(C1)` (unstake/close path) with a forged state
`(2,547,464,439,519,408, 3)` = `2,547,464,439.519408 PALM` and `reward_debt=3`.
Concatenation: `"2547464439519408" + "3" = "25474644395194083"` — **identical leaf serialization**, so the same Merkle proof and root (`04cb8a4416156d253e830a15a6ee42e1f140ec45df2426652cf26f8d231d5013`) were accepted.

The validator paid the forged stake amount from the pooled staking UTxO to the attacker and updated datum field `f0` (total staked) by subtracting the forged amount; `f0` went negative (`-100,551,802,968,894` units) even though the real attacker stake was only `254.746443 PALM`.

## Path / exploit transaction

**Real mainnet exploit (stage-2 accepted, `valid_contract: true`):**
`90177bafbace1b7a430c7e6487ca9ddfec528ad74a724f41901a3821c7d4db4a` (block 14384875, timestamp 1798401674; fee 1,500,000 lovelace = 1.5 ADA).

- Inputs:
  - staking UTxO `181fc1db…:1`: 5,000,000 lovelace + `palm_staking_singleton` + **2,547,490,160,059,833 units PALM**; datum root `04cb8a44…`, `f0=2,446,912,636,550,514`, `f1=3,736,816,976,569,178,247,777` (reward index), field8 guard credential `Script(219ad85c…d0de690)`.
  - guard UTxO `28afafa6…:0`: 6,000,000 lovelace + 1 `palm_staking_proxy_guard_token`, datum action `C1(C1)`, owner `7eb06d74…`, stake credential `7d25ebe0…`.
- Outputs:
  - attacker `addr1q9ltqmt5…` (payment credential `7eb06d74…`, the real guard owner): 4,500,000 lovelace + **2,547,464,439,519,408 units PALM**.
  - staking UTxO recreated: 5,000,000 lovelace + singleton + **25,720,540,425 units PALM** (remaining dust), datum `f0=-100,551,802,968,894`, new root `8fd851ed…`.
- The attacker withdrew **2,547,464,439.519408 PALM** (10,000,000× their true stake) and drained the pool from 2,547,490,160.059833 to 25,720.540425 PALM. The transaction's staking redeemer is `C0(C1[C1[]], Map{7eb06d…: C0(2547464439519408, 3)}, Map{}, Map{proof}, Map{proof})`.

**Local reproduction / deployed-code simulation:** `aiken tx simulate --cbor ...` (Aiken 1.1.24 UPLC CEK evaluator) on the exact transaction history and deployed script bytes returns success for the exploit tx and for alternative decimal-split collisions of the same leaf string, and rejects a non-colliding state or a mutated guard field. Logs are in `research/campaigns/remaining-defi-categories/waves/wave_39/work/palm-economy/evidence/`:
- `01_exploit_tx_90177baf_ACCEPT.log` — real exploit tx accepted (Spend[0], Spend[1], Mint[0]).
- `02_collision_split_1e6x_ACCEPT.log` (`(254746443951940, 83)` = 1,000,000× original; same concatenated string) accepted.
- `03_collision_split_10x_ACCEPT.log` (`(2547464439, 5194083)` = 10× original) accepted.
- `04_original_state_ACCEPT.log` (`(254746443, 95194083)`) accepted.
- `05_non_collision_REJECT.log` (`(2547464439, 5194084)`) rejected (`Spend[0]` script failure).
- `06_guard_field8_zero_REJECT.log` — b02a53-style user tx with datum field8 changed to `Script(0x00..00)` rejected.
- `07_admin_C6_baseline_ACCEPT.log`, `08_admin_C6_bogus_required_signers_REJECT.log` — admin action C6 baseline accepted, bogus required signers rejected (2-of-5 multisig enforcement).

The simulator executes the deployed PlutusV3 script bytes from Koios `script_info` (hash `b9a405…` matches the on-chain payment credential), not a model; no source re-implementation is used.

## Before / after state

| State item (6-decimal PALM units) | Before exploit (`181fc1db…`) | After exploit (`90177baf…`) | Latest pinned (after admin pause `e1fdaa…`) |
|---|---:|---:|---:|
| Staking UTxO PALM balance | 2,547,490,160,059,833 (2.547B PALM) | 25,720,540,425 (25,720.54 PALM) | 147,023,327,969,614 (147.02M PALM) |
| Datum `f0` total staked | 2,446,912,636,550,514 | **-100,551,802,968,894** (negative) | 46,792,992,084,879 |
| Datum `f5` Merkle root | `04cb8a4416156d253e830a15a6ee42e1f140ec45df2426652cf26f8d231d5013` | `8fd851eda25dab1c6b5dd132aa7f15927d70be19afad0e0f85cb457b83e5db98` | `cd96fce4b2835788c992feb443294b2afc55a6dd80fd77714619e78967a54ea1` |
| Datum field8 guard credential | `Script(219ad85c…d0de690)` | `Script(219ad85c…d0de690)` | **`Script(0x00…00)`** (admin tx e1fdaa, 2-of-5) |
| Attacker/user state `(amount,reward_debt)` | `(254746443, 95194083)` | forging `(2547464439519408, 3)` accepted | (leaf removed from tree at 90177) |
| Staking UTxO PALM output to attacker | — | 2,547,464,439,519,408 units = 2,547,464,439.519408 PALM | — |

## Economics

- Token valuation implied by DefiLlama's pinned TVL ($1,028.1912 for 147,023,327.969614 PALM): **$6.993388e-6 / PALM**.
- Exploited withdrawal nominal value: `2,547,464,439.519408 × 6.993388e-6` = **$17,815.41**.
- Transaction fee paid: 1.5 ADA (2,005,148 was tx e1fdaa admin fee, not 90177). Net token value after fee is massively positive at nominal protocol valuation; actual sale realization is limited by DEX depth (liquidity risk noted). Even the smallest accepted collision split (`10×` / `1,000,000×`) is far above fees.
- Current remaining protocol-custodied PALM: staking 147,023,328 (≈$1,028), reward release 222,045,657 (≈$1,553), emissions vault 17,320,812,135 (≈$121,131), guard 5,013,898 (≈$35). Total ≈$123,747 nominal. Only the staking pool was drained historically; the exploit can be repeated against the staking pool if the guard credential is restored.

## Current state / residual risk (latest block 14386104)

Immediately after the exploit, normal user deposits resumed and the staking pool grew to 147,023,327.969614 PALM. At block 14386104, a 2-of-5 multisig admin transaction `e1fdaa0cce5d9559e1aa5af7a098fdaff0abf57fb85c9e5a86d25bc905a714a5` executed staking action `C6(C1(0x00…00))` and changed datum field8 from `Script(219ad85c…)` to `Script(0x00…00)`. Guard credential comparison in the validator makes all normal user actions (which spend a guard UTxO at that credential) fail at the latest snapshot (simulated in `06_guard_field8_zero_REJECT.log`); the portal `portal.palmeconomy.io` also serves an "under maintenance — staking, unstaking and harvesting unavailable" page. This is an admin emergency freeze, not a code fix: the immutable validator still contains the decimal-concatenation collision, and restoring/replacing the guard credential (admin action) re-enables the exploit path. Reward/emissions vaults remain live and hold 17.7B PALM; normal reward-release action requires paired reward+emissions spends with exact output constraints, and admin withdrawal (action C4) requires 2-of-5 signatures; no unprivileged direct payout path was found in the tested mutations. The staking pool's 147M PALM is frozen but not withdrawn.

## Risks / reproduction

- **Reproduction:** re-run the exact historical transaction or any decimal split of `"25474644395194083"` with matching `f0`/output accounting in `aiken tx simulate`; simulation files and logs are under `waves/wave_39/work/palm-economy/evidence/`. No mainnet broadcast was performed (read-only rule).
- **What would invalidate:** if the validator did not actually hash concatenated decimal fields (refuted by `coll_10_7`, `coll_11_6`, `coll_12_5`, `coll_13_4`, `coll_15_2b` all accepted with different splits versus `noncollide` rejected), or if tx 90177baf were admin/multisig-signed (it is signed only by the single owner key `7eb06d74…`; required_signers absent).
- **Fix direction:** domain-separated fixed-width or length-prefixed leaf serialization (e.g., `serialiseData(Constr 0 [amount, debt])` or fixed-width ints / hash of canonical Data), then rebuild/redeploy validator and rotate guard credential. Admin freeze must remain in place until redeployment.
- **Non-EVM tooling note:** Cardano has no practical randomized fuzzer for raw PlutusV3 compiled scripts here; evidence is deployed-code transaction simulation plus on-chain exploit transaction, plus 10 mutation controls.

## Evidence paths
- Address set: `research/campaigns/remaining-defi-categories/addresses/palm-economy.json`
- Work dir: `research/campaigns/remaining-defi-categories/waves/wave_39/work/palm-economy/`
  - `discovery/` (script CBOR, script_info, creation txs, assets, address info, tx history, recent full txs)
  - `evidence/01…08*.log` (aiken tx simulate logs)
- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_39/results/palm-economy.json`
