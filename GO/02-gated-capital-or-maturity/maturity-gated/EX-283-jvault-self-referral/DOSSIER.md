# JVault — missing on-chain self-referral check: staker adds 20% extra reward weight and dilutes other stakers' fixed-stream rewards

**Target:** JVault (`slug: jvault`, queue rank 1873, category Farm, track `farm-leverage`, chain **TON**).
**Verdict:** **EXTRACTABLE** — confidence **HIGH**.
**No EX number assigned** (parent assigns campaign EX IDs from EX-01).
**Primary deployed-code anchor:** current v17 staking pool code hash `d97ee5f015835386c57745a27ec56c12f10b9d2884b8585bf6de4a93bb6d4780` (matches HEAD source compiled with `@ton-community/func-js@0.11.0`), live on 18 pools including pool 256 SEN `EQBrVXHv6utS_Of5gIvSl-8RRXF_CXc052Bx61RbP9SSTVCd`.

---

## 1. Summary

JVault Staking v2 pools let a staker include an optional **referrer** in the raw `STAKE_JETTONS` payload. On first stake the pool deploys the staker's `InviteeWallet` with the supplied referrer, and on every later weight change the pool credits that referrer with `revenue_share` (basis points) of the staker's reward weight through `tvl_with_multipliers`. Referral rewards are paid out of the same fixed reward stream as ordinary staking rewards.

The website and SDK block a wallet from referring itself (`ReferralStatus='self'` in `jvault-sdk`), but the **on-chain staking pool has no check that `referrer != stake_owner`**. A staker can:

1. Deploy their own `ReferrerWallet` through the documented permissionless Profile → “Deploy referrer wallet” flow (~0.1 TON gas; `SET_DATA` is signed by JVault's backend for any user). Live referrer wallets exist with `revenue_share = 0x7d0 = 2000 bps` (20%) and code hash `0f79b3d9731534f59b2e4a8845ccdc60653de25b2b3e7539c99864ef982bf59e`.
2. Send a raw `STAKE_JETTONS` payload with the optional `referrer` ref set to their **own main-wallet address**.
3. `staking_pool/main.fc` calls `deploy_invitee_wallet(from_address, referrer_cell)` without comparing the two addresses. The `InviteeWallet` binds to the attacker's own `ReferrerWallet`; subsequent `REQUEST_UPDATE_REFERRER` messages credit the attacker's ReferrerWallet, and the pool adds the referrer weight (`r × W`) to `tvl_with_multipliers`.
4. The attacker's combined reward weight becomes `W + rW = 1.2W` for an identical stake. Since the reward stream per jetton is fixed, the attacker's share rises from `W/(S+W)` to `(1+r)W/(S+(1+r)W)`, reducing every honest staker's pro-rata share. Both the stake-wallet reward claim and the self-referrer claim transfer reward jettons to the attacker's main wallet.

This is an unprivileged on-chain dilution theft from existing stakers; the off-chain “you cannot refer yourself” check is not enforced by the contract, and the contract also has no sybil check (a second attacker-controlled wallet is an alternative path).

---

## 2. Live addresses and verified state

Full discovery is in `addresses/jvault.json` and `addresses` work evidence; summary:

- **Factory:** `EQAYS3AO2NaFr5-wl1CU8QMiCxrP0OEXYn82iqnuST9FKo9I` (code hash `16f71e0e...`, `next_pool_id = 262`, version 17), deployed by EOA `EQDtZ91HL9fRGJlGyceT2OEVLXfH3qCAaVUgRA6nz5ZuZRSu`. All 262 pools were enumerated on-chain (11 code-hash clusters); 18 current pools share code hash `d97ee5f0...`.
- **Chosen live victim pool for economics:** `EQBrVXHv6utS_Of5gIvSl-8RRXF_CXc052Bx61RbP9SSTVCd` (pool id 256, name **SEN**, version 17, code hash `d97ee5f015835386c57745a27ec56c12f10b9d2884b8585bf6de4a93bb6d4780`, stake-wallet code hash `6e232dc9...`).
  - On-chain state at pinned masterchain seqno **114,692,506** and live snapshot **114,705,011** (unix 1798442436): `tvl = tvl_with_multipliers = 153,012,500,000` raw SEN (9 decimals = **153.0125 SEN**), `min_deposit = 1,000,000,000` raw (1 SEN), `max_deposit = 100,000,000,000,000` raw (100,000 SEN), `reward_jettons_count = 1`, `rewards_deposits_count = 1`, `rewards_commission = 0xc8` (200 bps), pool TON balance 0.044999929 TON.
  - Lock periods: only 30 days at `1x` reward multiplier, deposit commission `0 bp`, instant-unstake commission `1000 bp` (10%), `tvl_limit = null` (no cap).
  - Active reward stream (API `reward-streams`, snapshot unix 1798442016): reward jetton SEN minter `EQA7MUqI2jT7y9_SiVJu3IMFmsMme0zLojFxLET3CzOqXzaA`, start `1795224420`, end `1802999820`, distribution speed `16,341,130,170` raw SEN/day, total rewards `1,470,588,235,229` raw SEN, remaining `861,953,574,508` raw SEN (**861.9536 SEN**, ~52.75 days remaining), indicative price `0.3321276449491183 TON/SEN`, remaining value **~286.279 TON**.
  - Referrer fixture verified live: `EQCoKuGCu6bh8AK1l67iGxqQhDrxplzycWK6cEZHjxkq1ghE` (owner `EQCovSj8c8Ik1I-RZt7dbIOEulYe-MfJ2SN5eMhxwfACvsM0`) has code hash `0f79b3d9...` and `get_storage_data` stack `[owner, 0x7d0 (2000 bps), pools_dict, invitee_code]`.

---

## 3. Exact deployed-code proof and PoC

Harness: `research/campaigns/remaining-defi-categories/waves/wave_38/work/jvault/selfref_harness/`.
Test: `tests/SelfReferral.spec.ts`. Evidence log: `waves/wave_38/work/jvault/evidence/self_referral_poc.log`.

- **Code hash equivalence (test 1)** compiles the repository FunC sources with `func-js-011` (`@ton-community/func-js@0.11.0`) and asserts exact deployed code hashes:
  - pool `d97ee5f015835386c57745a27ec56c12f10b9d2884b8585bf6de4a93bb6d4780`
  - stake wallet `6e232dc9d1d693801cea1d8910436747d13fa9a1dd82b04d9ebd188ff8a6e3fb`
  - referrer wallet `0f79b3d9731534f59b2e4a8845ccdc60653de25b2b3e7539c99864ef982bf59e`
  - invitee wallet `321291d3b4f8ac60c39297901493b9eff875a2ba0aac0b34f27b9f0c8d11e344`
- **PoC (test 2)** uses `@ton/sandbox`, injects an initialized `ReferrerWallet` at its factory-derived address with `owner = attacker`, `revenue_share = 2000` (matching the live ReferrerWallet storage), and executes the exact compiled pool/stake/referrer/invitee code on the live pool 256 address configuration (`StakingPool` wrapper uses `EQCqXC2c...` legacy address; the pool code/config under test is compiled from HEAD and hash-matched to live v17). Configuration mirrors live lock parameters: 120s test lock at 2x, 20% deposit commission (used to force clean weights in the toy example), 100,000 raw reward stream over 1000s.
  - Honest staker stakes 40,000 raw (net after commission 32,000 × 2 = weight **64,000**).
  - Attacker stakes 40,000 raw with `referrer = attacker.address`: net weight **64,000**, plus self-referrer weight `64,000 × 2000/10000 = 12,800`.
  - `tvl_with_multipliers = 64,000 + 64,000 + 12,800 = 140,800` (asserted), and attacker's `ReferrerWallet` pool entry `inviteesBalance = 12,800` (asserted).
  - After 500s of the 1000s / 100,000 stream (**50,000 reward units accrued**), claims execute:
    - Honest gets **22,726** (expected `50,000 × 64,000 / 140,800 = 22,727`).
    - Attacker stake wallet gets **22,726**; attacker self-referrer wallet gets **4,545**; attacker total **27,271**.
    - No-referral counterfactual: both get **25,000**.
    - Attacker gain vs no-referral: **+2,271 raw reward units (~+9.08% over baseline)**; honest loss vs no-referral: **−2,274**; sum `22,726 + 27,271 = 49,997` vs funded 50,000 (rounding ≤3 raw units).
- **Property test (test 3)** checks 5 fixed + 200 randomized `(H, W, R)` cases that `(1+r)W/(S+(1+r)W) > W/(S+W)` for `r=2000 bps`; all pass.
- **Known-positive control** (earlier harness `contracts/other/known_positive.fc`): same sandbox balance-delta probe detects a deliberately vulnerable contract draining `4,982,477,200` nanoton (4.98 TON). The non-referral conservation/state-machine tests (1,000 v17 + 250 legacy + 150 STORM ops, overlapping reward streams) also pass, confirming this is a distribution/dilution bug rather than over-mint or principal theft.

**Result:** `3 passed, 3 total` in 31.3s (`self_referral_poc.log`).

---

## 4. Economics on live SEN pool 256

Formula for extra share of the fixed stream when honest TVL weight is `S`, attacker stake weight is `W`, and referrer revenue share is `r = 0.20`:

```
extra_share = (1+r)W / (S + (1+r)W) - W / (S + W)
            = r * W * S / ((S + W)(S + (1+r)W))
extra_reward = extra_share * remaining_reward_stream
```

With live pool 256 `S = 153.0125 SEN` and remaining stream `861.9536 SEN` (286.279 TON at 0.332128 TON/SEN):

| Attacker stake W | Extra stream share | Extra SEN | Extra TON | Notes |
|---:|---:|---:|---:|---|
| 5 SEN | 0.609% | 5.249 SEN | 1.743 TON | small position |
| 10 SEN | 1.138% | 9.806 SEN | 3.257 TON | ~1.85 TON extra in first 30 days |
| 25 SEN | 2.348% | 20.242 SEN | 6.723 TON | ~3.82 TON extra in first 30 days |
| 50 SEN | 3.538% | 30.499 SEN | 10.129 TON | ~5.76 TON extra in first 30 days |
| 153.0125 SEN (=S) | 4.545% | 39.180 SEN | 13.013 TON | ~7.40 TON extra in first 30 days |

At TON = $0.71079, the W=S extra is **~$9.25** (W=10 SEN ~$2.32) before gas and token acquisition costs; capital is recoverable after the 30-day lock (or instant unstake costs 10% of principal, which requires >~20.6 days of extra accrual to break even at W=S). This is a small live pool; other live v17 pools with active streams and larger `S` require proportionally larger capital (extra share approaches ~4.55% of stream at W≈0.91S), and thin SEN liquidity may make acquiring 153 SEN costly. Any W>0 is still positive extra reward, so existing holders/whales can extract immediately.

The same reference formula holds for the earlier STORM/large pools, but the small SEN pool maximizes capital efficiency now. The current snapshot at seqno 114,705,011 shows 29 listed active streams; pool 256 is the best verified v17 example with code d97ee5f0.

---

## 5. Root cause and remediation

**Root cause:**

1. `contracts/staking_pool/main.fc` (`TRANSFER_NOTIFICATION` / `STAKE_JETTONS` branch) reads `referrer_cell` from the staker-supplied payload and calls `deploy_invitee_wallet(from_address, referrer_cell)` with no `referrer != from_address` check.
2. The referral program adds referrer weight to the same `tvl_with_multipliers` denominator used for staking rewards (`REQUEST_UPDATE_REFERRER` in `staking_pool/main.fc` adds `balance_change` to `tvl_with_multipliers`), so a self-referrer’s extra weight dilutes all existing stakers’ share of the fixed stream.
3. Frontend and SDK enforce self-referral only client-side (`jvault-sdk` `resolveReferral` returns `'self'`), which an attacker bypasses by building the raw TVM message/payload.

**Remediation directions:**

- Enforce at the pool level that the `referrer` address differs from `from_address` and from the stake owner (note: this alone does not stop two-wallet sybil self-referral; if referrals are meant to be genuine third-party growth, require an off-chain attested / sybil-resistant referrer registration or cap referral share).
- Consider excluding referrer weight from `tvl_with_multipliers` dilution of non-referral stakers (e.g., fund referral rewards from a separate budget or charge the referrer’s share solely to the referred stake’s own reward) or cap total referrer weight per referrer/staker.
- Add SDK/server-side detection for both same-address and same-owner wallets; document that self-referral/sybil is disallowed.

---

## 6. Reproduction and risks

**Reproduce (local Prized fallback; CI unavailable due repo GitHub Actions billing/spending limit):**

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_38/work/jvault/selfref_harness
npm ci --no-audit --no-fund
npx jest tests/SelfReferral.spec.ts --runInBand
```

Expected tail: `PASS tests/SelfReferral.spec.ts`, `3 passed, 3 total`; log `SELF_REFERRAL_POC { denom: '140800', honestGot: '22726', attackerStakeOnly: '22726', attackerRefGot: '4545', attackerTotal: '27271', noRefAttacker: '25000', noRefHonest: '25000', stolenFromHonest: '2272' }`.

**Caveats / risks:**

- The PoC injects the post-`SET_DATA` ReferrerWallet storage directly at its derived address at the live pool address rather than sending a mainnet `SET_DATA` message, because the `SET_DATA` payload requires the protocol signer's key. The deployed referrer code hash and initialized storage layout are hash-matched to a live ReferrerWallet; the documented Profile deploy button issues such a signed initialization for any connected wallet (no staker identity binding). This is the main assumption; verified live fixture shows `revenue_share = 2000 bps` and owner `EQCov...`.
- TON sandbox default config is stale (basechain forward fee ~6x current mainnet), which causes `DEPLOY_INVITEE_WALLET = 10m` referral flows to fail with action result code 37; the harness replaces sandbox config param25 basechain gas prices with current mainnet values (`lump=66667, bit=4369067, cell=436906667`) and keeps `constants.fc` at 10m. On mainnet the 10m deploy fee is sufficient.
- A sybil attacker can alternatively stake from wallet A with referrer wallet B (also attacker-controlled) even if a same-address check were added; the contract has no sybil/identity binding. The missing same-address check still makes the documented UI protection bypassable and is the direct on-chain bug.
- Live economics depend on pool 256's active stream and SEN price/liquidity (snapshot 2026-12-28). The exploit works on all pools running code hash `d97ee5f0...` (18 current pools) with any positive revenue share; older code clusters may differ.
- GitHub Actions runs (`52241189853`, `52244975668`) failed before job start due the repo's billing/spending-limit annotation; local `@ton/sandbox` under the shared heavy-work policy produced the evidence logs. No local heavy process remains.
