# Obyte Friends — old AA unbounded term date overflow + uncapped referral reward mint (EXTRACTABLE, HIGH)

**Target:** `obyte-friends` (queue rank 835, wave 17 agent 18)
**Chain:** Obyte mainnet (DAG; Obyte AA, no EVM)
**Primary vulnerable contract (Obyte AA):** `FRDOT24PXLEY4BRGC7WPMSKXUWUFMUMG`
**Related/fixed family:** `FRDOJX6EL3STQRKZVJ4V6E6L4TKBHAEA` (official 2026-06-07 relaunch, fixed)
**Old FRD asset:** `URuZVWATxJhy1mmlCbgbXBrPBH6xzbhTUJ0bmpLTtcw=` (constants.asset)
**Old governance AA:** `TDPGEXEUNXQFV2SVTJEKGDTL4EDFS226`; old rewards library: `TU54DXPXLYIMRMKYURIIEYHVMBDBKOCD`
**Definition (old, live):** `get_definition` nonce 271875, canonical JSON sha256 `ecbca94512c9a12b1b36969b0d3b231b4dc477247ac3a3c64ea33454ad93680d`, definition unit `thNHalb5bQc40qGSUUcTXDcuElQxodiWA0RIMwdaChI=` authored by `3Y24IXW57546PQAPQ2SXYEPEDNX4KC6Y` (2025-12-29)
**Definition (fixed new AA):** nonce 381562, sha256 `3dbc8be9870b6d94173d969042d40dd4f8d9c40b59d5bfb7612b1d4b151dfcc6`, definition unit `ESJfdlBSdGAYckH7CiALDusTs1YLoWUIJ8qNBckEfHY=` authored by same address (2026-06-07)
**Snapshot / pinned MCI:** Obyte main-chain index `12291983` (2026-12-23), hub read-only state.
**Evidence:** `research/campaigns/remaining-defi-categories/waves/wave_17/work/obyte-friends/evidence/` and `poc/poc_obyte_friends.py`.

## 1. What it is and which deployment is the target

Obyte Friends is a SoFi autonomous agent (AA) on the Obyte DAG. Users lock GBYTE / FRD / approved external assets for ≥1 year and earn FRD rewards by becoming friends; referral deposits pay an immediate reward to a referrer. DefiLlama `projects/obyte-friends/index.js` hardcodes `FRIENDS_AA_ADDRESS = FRDOT24PXLEY4BRGC7WPMSKXUWUFMUMG`; `api.llama.fi/protocol/obyte-friends` TVL $1,521.61 (2026-12-23) is exactly the old AA's base balance (360.313771288 GBYTE). The official website/FAQ/bitcointalk migration post (2026-06-07, topic 1608859 post 22551 by the founder) say the old Friends was vulnerable and relaunched at a new AA `FRDOJX6...` with new token FRD_NEW. DefiLlama still targets the old AA; both families were mapped.

Old AA snapshot balances/state (hid read-only `get_aa_balances`, `get_aa_state_vars` at MCI 12291983):
- base: **360,313,771,288 bytes = 360.313771288 GBYTE** (~$1,510.18 at GBYTE_USD 4.191295)
- old FRD: **332,106,373,065 raw = 332.106373065 FRD** (Oswap FRD_USD 6.950216 => nominal $2,308.21)
- S/oCES asset 500 raw, qJo asset 10 raw
- `total_locked` = **584,858,018,108 raw FRD = 584.858018108 FRD**
- `total_locked_bytes` = **360,311,482,000 bytes = 360.311482 GBYTE**
- base surplus = 2,289,288 bytes; FRD shortfall vs claims = 252,751,645,043 raw (252.751645043 FRD)
- new fixed AA `FRDOJX6...`: base 119,000,078,991 bytes (119.000078991 GBYTE), 2 real users + 6 ghosts; its default `rewards_aa` `Y3RJ7A7S7QOY5CQNYWLIBU6J5F3HLGU7` is undefined (`get_definition` data null, no explorer tx) so its friendship/reward path is currently not usable.

## 2. The bug

### 2.1 Unbounded locking term overflows the ISO date string (root cause)

Old AA deposit case (`messages.cases[3].init`, lines 253-255 of rendered definition):
```
$term = trigger.data.term OTHERWISE 365;
require($term >= 365, "minimum term is 365 days");
$new_unlock_date = timestamp_to_string(timestamp + $term * 86400, 'date');
```
There is **no upper bound** on `$term`. GitHub commit `4d227072fd` later added `AND $term <= 3650`; the fixed new AA contains `require($term >= 365 AND $term <= 3650, ...)`. The live old AA definition (nonce 271875) has no max.

With a huge term the date leaves the 4-digit-year range and `timestamp_to_string(...,'date')` returns a signed extended-year string beginning with `+`, e.g. term `3650000` days → `+012019-10` (at deposit time 2026-06-08) or `+012020-05` (today). The withdrawal case (`messages.cases[5].init`, line 4) checks the lock by lexicographic string comparison:
```
require(timestamp_to_string(timestamp, 'date') >= $user.unlock_date,
        "your balance unlocks on "||$user.unlock_date);
```
Current dates look like `2026-12-23` (first char `'2'`, ASCII 0x32); the overflow date begins with `'+'` (ASCII 0x2B), so `"2026-..." >= "+012019-10"` is **true**. The 1-year lock is bypassed: the account can withdraw immediately.

The same date check is also used by `$get_sqrt_balance` governance voting and friend-connect eligibility (`require($user1.unlock_date >= $min_unlock_date)`), where the `+` date sorts **below** normal dates, so the overflow account cannot vote/make friends; but it can deposit and withdraw.

### 2.2 Uncapped, recurring referral reward in FRD

Deposit case computes, on **every** deposit (not just first deposit, not only when fresh capital stays locked):
```
if ($user.ref){
  $referrer = var['user_'||$user.ref];
  $bReferrerEligible = $referrer.unlock_date >= $min_unlock_date;
  if ($bReferrerEligible){
    if (!$user.no_referrer_deposit_reward)
      $ref_reward = floor($received_amount * 0.02
        + ($received_bytes_amount * 0.01
           + $received_deposit_asset_amount * $exchange_rates.min * 0.01) / $ceiling_price);
  }
}
```
The reward is emitted as a payment in the old FRD asset `URuZV...` directly to the referrer (`payment` message in `messages`). The old AA is the definer/issuer of FRD (`issued_by_definer_only: true`, AA as definer), so the Obyte AA engine allows its FRD balance on reward pages to go negative and auto-issues new FRD (`ocore aa_composer.js`: "It can get negative if we are issuing coins"; issuer auto-issue path). There is **no cap, no one-time nonce, no requirement that the deposit remain locked**.

Attacker needs two permissionless Obyte accounts:
1. **R (referrer)**: attested on a messaging service (attestors `JBW7...:5KM...`; anyone can link Telegram/Discord via Obyte wallet), deposit ≥ 5e9 FRD-equivalent (~9.85 GBYTE at current `ceiling_price` ≈ 1.98) with **normal** `term=365` (no overflow) so `R.unlock_date = now+365d >= $min_unlock_date` (exact equality, both use `timestamp+31536000`). R is eligible to receive referral rewards.
2. **F (farmer)**: attested messaging account, first deposit with `data={deposit:'1', term:'3650000', ref:R}` and ≥ threshold value. F's `unlock_date` becomes `+0120xx-xx`.

Cycle:
- F sends `deposit` with base output X, `term='3650000'`, `ref=R`. Old AA accepts, credits F.balances.base = X−10,000, sets F.unlock_date to `+...`, and emits FRD payment `floor((X−10000)*0.01/ceiling_price)` to R (2% if depositing FRD).
- F immediately sends `withdraw`. Because `"2026-..." >= "+0120xx-xx"`, F's 1-year lock check passes; AA pays F.balances.base back (minus the AA-side 1,000-byte governance fee) and zeroes F balances.
- Repeat. Principal X is recovered each cycle; each cycle mints additional old FRD to R. As issuer, the AA is not limited by its current 332.106 FRD balance; even if viewed as balance-limited, 332.106 FRD is already drainable.
- After ~5 FRD has been minted to R, R can call `replace` (send FRD to AA, receive its own locked base at `ceiling_price`) to release R's ~9.85 GBYTE seed early, eliminating the one-year lockup.

### 2.3 Live on-chain proof that the exact sequence already executed

Obyte mainnet units (all read-only queried from hub `get_aa_response_chain`/`get_joint`; saved in evidence):
- Trigger `5G8BZMeyWsNhcufr9wNTPHNkzEdApJjtx+rk+99Z0xQ=` (MCI **12013074**, 2026-06-08 15:15:09), author `VVF7WIGIHT52JRGKPPIF5WFOV22Z46DD`:
  - `data = {deposit: "1", term: "3650000"}`, base output to AA **6,400,000,000,000 bytes (6,400 GBYTE)**
  - AA response `KDpvMWKdNJPE58NwOhR5AgB/o+ivDfG72kVanfstmCc=`: `message: "Deposited"`, `unlock_date: "+012019-10"`, event `bytes_amount: 6399999990000`, **`ref_reward: 47405066935` raw FRD (47.405066935 FRD)** paid to referrer `3Y24IXW57546PQAPQ2SXYEPEDNX4KC6Y` (payment message asset `URuZV...`, outputs 47,405,066,935 to referrer + 327,374,933,065 change to AA).
- Trigger `pG2lmUetsXOLPWia1KiMZuAQUTGUJwIgyeqoN/59Lpc=` (MCI **12013079**, 2026-06-08 15:16:18), same author:
  - `data = {withdraw: "1"}`
  - AA response `kbwwI0JeUYccfRBHopN1Gk7pRwLbSKz0Oby8YKV7owM=`: `message: "Withdrawn"`, event balances `{base: 6399999990000, frd: 0}`; payment outputs `VVF... 6,399,999,990,000 bytes`, `TDPGEXE... (governance) 1,000 bytes`, and base change to self. The deposit was withdrawn **109 seconds later** despite a 1-year lock.

At the current snapshot the old AA still accepts the same trigger: `poc_obyte_friends.py` dry-runs a VVF deposit with `term=3650000`; response is not bounced, `unlock_date: "+012020-05"`, updated base balance 9,999,990,000. Controls from the same script:
- fixed new AA `FRDOJX6...` with the same `term=3650000` **bounces**: `"minimum term is 365 days and maximum term is 3650 days"`.
- normal old-AA user `3QMXYRPPTUDLNYQ2LHZICEU5RZWZ6KKG` withdraw dry-run **bounces**: `"your balance unlocks on 2027-05-03"`.

## 3. Economics (net positive; exact caveats)

Transaction fees on Obyte are tiny: each trigger pays 10,000 bytes (~0.00001 GBYTE) to the AA for processing; a deposit + withdraw cycle ~0.00002 GBYTE = **~$0.000084** at GBYTE_USD 4.1913.

Reward per cycle (base deposit X, current `ceiling_price` = 2^((now−1767275655)/31536000) ≈ 1.975):
`ref_reward_raw_FRD = floor((X − 10000) * 0.01 / ceiling_price)`
For X = 100 GBYTE (1e11 bytes): ref reward ≈ **0.506 FRD per cycle** (at 200 GBYTE ≈ 1.013 FRD).

- Nominal value of old AA's current FRD balance 332.106373065 FRD at Oswap v2 `FRD_USD = 6.950216310327` = **$2,308.21**. Because the AA is the issuer, the attacker can mint more than the current balance via referral cycles; FRD can also be used in old AA `replace()` to release each user's own locked base (old AA has 360.311482 GBYTE of locked base; ~1.975 GBYTE released per FRD, about 183 FRD releases all locked base).
- **Liquidity caveat (honest):** the old FRD/GBYTE Oswap v2 market `RYD36EAZWEZVNZ6T2KJI4HJJH6ABYYI5` holds only 16,624,573 raw FRD (0.016624573 FRD) and 27,503,727 bytes (0.027503727 GBYTE ≈ **$0.1153**). Direct DEX-realizable profit from dumping minted FRD is therefore only ~$0.115 (still > $0.000084 gas; net positive), while the bulk of the nominal FRD value requires OTC sale to users who need FRD to `replace()` their own locked base or use of the inflation itself. Oswap metadata for old FRD still shows a non-zero quote but zero 24h volume; founder's post calls old FRD "essentially worthless" and says users can ask him to mint old FRD or do it themselves to release locked GBYTE via `replace()`.
- The 360.313771288 GBYTE base reserve is **not** directly stealable by an outside attacker in the paths found: base debit is per-account (`user.balances.base`), `withdraw` resets only trigger.address's balance, and `replace` requires `user.balances.base >= out_bytes`. The base surplus is 2,289,288 bytes and reconciles to `total_locked_bytes` plus that surplus.

## 4. Secondary live issue (same old AA, fixed in new AA)

`messages.cases[4].init` (friend connect/follow-up) in old AA:
```
$index = $bConnect ? 'initial' : 'followup_'||$days;
if ($user2.ghost)
  $friendship[$index] = {first: $friend, ts: timestamp};
if (!$friendship[$index]) { ... }
else {
  require(!$friendship[$index].accept_ts, ...);   // OLD: after ghost overwrite
```
For a ghost friend (`user2.ghost`), the overwrite clears `accept_ts` (and stored rewards) before the "already paid" check, so a user who satisfies the ghost streak/daily requirements can repeat the ghost initial/followup reward payout when eligible. GitHub commit `0c394984d0` ("check friendship before overwriting for ghosts", 2026-03-12) moved `require(!accept_ts)` before the ghost branch; fixed new AA has that order. This is a secondary reward-repeat bug; it is not needed for the main term-overflow mint and requires ghost-friend eligibility/streak, so it is not the primary PoC.

## 5. Path summary

1. Permissionless accounts: `3Y24...`-style Obyte EOA addresses with messaging attestation (Telegram/Discord link via official wallet service); `min_balance_instead_of_real_name` = 5e9 (5 FRD-equivalent) at snapshot. Create R with normal term 365 and ~10 GBYTE (or 5 FRD) so R.unlock_date = now+365d = min_unlock_date.
2. Create F with ref=R; first deposit `term=3650000`, base/FRD value ≥ threshold; F.unlock_date = `+0120xx-xx`; refund/referral FRD paid to R via AA issuer payment.
3. F calls withdraw; current date `2026-...` lexicographically ≥ `+0120...`; F recovers principal immediately.
4. Repeat deposit/withdraw; each cycle mints 1% (base) or 2% (FRD) of deposit in FRD to R. Recover R's locked seed with `replace` once enough FRD has been minted, then continue draining/minting old FRD.
5. Optional: sell old FRD on Oswap/OTC to locked-base users needing `replace()` (limited pool depth as above).

## 6. Reproduction

Run read-only:
```
python3 [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_17/work/obyte-friends/poc/poc_obyte_friends.py
```
It fetches live hub definitions/state, asserts old AA lacks max term and has ghost overwrite before accept check, runs `light/dry_run_aa` for old deposit term 3650000 (accepted, `+` unlock date), new AA fixed control (bounced max term), normal-user withdraw control (bounced), replays on-chain units `5G8BZ...`/`pG2lm...`, and prints economics. Output saved at `.../evidence/poc_output.json`. No transactions are broadcast; all calls are read-only hub/explorer HTTP.

## 7. Risks / notes

- The target old AA is deprecated after the official 2026-06-07 migration, but remains live, retains DefiLlama TVL $1,521.61, and is still exploitable at the snapshot (the exact exploit was executed on-chain 2026-06-08 by VVF and paid 47.405 FRD referral reward, then withdrew 6,400 GBYTE immediately). DefiLlama/registry still point to it; a user/contract interacting with the old AA remains exposed.
- New AA `FRDOJX6...` fixed the term cap (365–3650) and ghost ordering; its `rewards_aa` default `Y3RJ...` is currently undefined, so its friendship/reward path fails (liveness issue) but no comparable fund-extraction bug was found. New AA holds 119.000078991 GBYTE.
- Old FRD is issuer-minted and old authoritative explorer snippet shows stale total supply/holders; exact supply is not a hard cap. The old AA's FRD balance shortfall vs `total_locked` (252.751645043 FRD) confirms claims are not 1:1 backed.
- No mainnet broadcasts or private keys used. Address discovery/evidence in `addresses/obyte-friends.json` and `waves/wave_17/results/obyte-friends.json`.
