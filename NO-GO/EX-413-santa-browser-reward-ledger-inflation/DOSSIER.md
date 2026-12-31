# Santa Browser — unprivileged reward-ledger inflation on Aptos (unbounded user-signed points + unguarded public balance setters; conditional on admin/off-chain claim settlement)

- **Campaign:** `remaining-defi-categories` — Wave 63, Agent 14, target B (`santa-browser`, queue/audit rank 3126)
- **Verdict:** **EXTRACTABLE — confidence MEDIUM** (conditional: real on-chain bug; payout requires named privileged/off-chain dependency — Santa's admin-signed claim/convert path or off-chain rewards backend honoring the on-chain ledger)
- **Protocol:** Santa Browser (`santa-browser`, DefiLlama id `7098`, category `Services`, primary track `services-tools`)
- **Chain:** Aptos mainnet (chain id 1 / Move VM), pinned ledger version **8702729562**, block height **1287998706** (2026-12-29), snapshot resource state read at ledger version `8702723110`–`8702729562`
- **Contract family:** package `rewards_system` at **`0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266`** — 32 Move modules, package version 4.3.0, `upgrade_policy: compatible`, `upgrade_number: 6`, `source_digest: 1F919A7E8D1FEFF8A4B6D3B2EE2F9BA5BA61208AE92EB71D58519A448001E628`
- **On-chain artifacts:** package/primary admin/treasury all at `0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266`; 10 delegated admin EOAs enumerated in `AdminRegistry` (`addresses/santa-browser.json` lineage). No other Santa package/contract/token found.
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_63/work/santa-browser/aptos_poc/tests/exploit_tests.move` (`aptos move test --skip-fetch-latest-git-deps`, **6/6 PASS**; log `.../evidence/aptos-poc-test.log`); source `.../work/santa-browser/evidence/sources/*.move`; state `.../evidence/aptos_state_summary.json`.

---

## 1. Deployment / discovery summary

DefiLlama lists Santa Browser on Aptos only, `module: dummy.js`, `address: null`; the fees adapter `fees/santa-browser/index.ts` hardcodes `SANTA_BROWSER_ADDRESS = 0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266` and reads `aptos.events` where `guid_account_address = 0xa9bb...` with `event_type = 2` and `string_event_id LIKE 'purchase_evt_%'`. On Aptos mainnet the account exists (sequence number 40591), publishes **only** package `rewards_system` (32 modules), and holds the PackageRegistry with full source for all 32 modules plus the manifest (`tests=0x42`, `rewards_system=admin=treasury=0xa9bb...`).

Live state at pin (see `evidence/aptos_state_summary.json`):

| Resource / state | Value at snapshot |
|---|---|
| Package | `rewards_system` 32 modules, 146,174 total bytecode bytes, v4.3.0, upgrade 6, policy compatible |
| EventStore | **86,112 cash events**, **6,016,924 points events**, 0 conversion events, 347 system events; cash unique_users **27,979**; last cash event `1774013052858679` µs = **2026-03-20T13:24:12Z** |
| RewardManagement | admin/treasury `0xa9bb...`; paused false; `total_points_distributed=0`, `total_cash_distributed=0`, `total_coins_distributed=0`; transfer_processed_events counter **0** |
| ConversionConfig | `global_pause=false`; `supported_coins=[]`; emergency_admins `[]` |
| AdminRegistry | 10 active delegated admins, each permissions `0x0102030405` (all five permissions), max_daily_rewards 1,000,000, max_batch_size 1,000 |
| Primary admin funds | **29,707,180 octas APT = 0.2970718 APT ≈ $0.0960** at $0.3233/APT; **0 USDT** (`0x357b0b74bc833e95a115ad22604854d6b0fca151cecd94111770e5d6ffc9dc2b`), **0 USDC** |
| 10 delegated admins | each only `0x1::account::Account`; 9 × 100,000 + 1 × 1,000,000 = **1,900,000 octas APT = 0.019 APT ≈ $0.0061**; 0 USDT/USDC; no RewardManagement resource |
| Live user example | `0x1c597...` RewardAccount: points_balance **440**, cash_balance **278**, total earned 440/278; activity log has `user_signed:true` points events and admin `Cash event ... Amount 1.74 USD` (see `evidence/aptos_live_user_sample.json`) |

State is genuine production reward ledger: user-signed `santa_points` events are recorded by the browser/wallet side, admin `santa_cash`/`record_cash_event` records purchases/cashback (DefiLlama's fee adapter reads the same purchase events). On-chain reward coin settlement (`claim_rewards` / `convert` / `direct_admin_transfer_coins` / `transfer_coins`) has **never executed on-chain** (`transfer_processed_events = 0`, `total_coins_distributed = 0`, `ConversionConfig.supported_coins = []`) and all EVM/FA balances on protocol-controlled accounts are tiny/dormant (last event Mar 2026); Santa's live rewards website/BFF (`api.santabrowser.com/quests/bff/v1`, `/points-conversion/quote|convert`, payout rails) tracks its own off-chain points/cash_cents and claims. Aptos Forum (2025-01-24) and Scribble Q3–Q4 FY25 state reward payouts / "Reward Claims on Aptos" are USDT on Aptos — the named off-chain/privileged settlement dependency.

---

## 2. Bug

Three coupled code-level authorization failures in the deployed `rewards_system` package (source recovered from on-chain PackageRegistry; `evidence/sources/*.move`, line numbers below; on-chain ABI in `evidence/aptos_modules_abi_summary.txt`):

### 2.1 User-callable `event_store::santa_points` accepts arbitrary unbounded `points: vector<u64>`

`event_store.move:2093` (`public entry fun santa_points`) — comment explicitly says "This function allows users to record their own points events without admin signature". It only checks `account::exists_at(user_addr)` (which is true for any funded Aptos account) and batch length/rate-limit event count (`rate_limiter::check_and_update_limits(user_addr, 0, 0, 0, len)`; defaults allow up to 100 events/day, and the limiter is first-created on demand). For each event:

```move
let point_amount = *vector::borrow(&points, i);       // attacker-chosen u64, no cap / no attestation / no measured-activity proof
let _tier_level = reward_management::get_account_tier(user_addr);
let (_, points_multiplier, _, _, _, _) = reward_management::get_tier_info_fields(user_addr);
let multiplied_points = (point_amount * points_multiplier) / 100;
account_common::add_points(user_addr, multiplied_points);
if (reward_account::exists_at(user_addr)) {
    let current_balance = reward_account::get_points_balance(user_addr);
    reward_account::set_points_balance(user_addr, current_balance + multiplied_points);
    ...
}
```

`record_batch_points_events_by_user` (`event_store.move:1936`) has the same user-only trust boundary. Neither function validates the amount against any server/admin signature, proof, or per-event/per-epoch cap. `santa_register` (`account_setup.move:163`) is a public entry that self-creates `AccountData`, `RewardAccount` (status ACTIVE via `activate_self_registered_account`), profile and pending-init for any account; so any unprivileged user can immediately call `santa_points` with arbitrary numbers (and as tier increases, the multiplier is applied on top).

### 2.2 Unguarded `public` balance setters callable by any attacker-published Move module

Because Move `public` functions are callable by any published module (no `friend` declaration; `friends=[]` for all 32 modules), an attacker can publish a tiny module and call these directly (all no signer / no admin check):

- `reward_account.move:1007` `public fun set_points_balance(user_addr: address, points: u64)` — arbitrary write to `RewardAccount.points_balance`
- `reward_account.move:1027` `public fun set_cash_balance(user_addr: address, cash: u64)` — arbitrary write to `RewardAccount.cash_balance`
- `reward_account.move` also exports unguarded `set_total_cash_earned`, `set_total_points_earned`, `set_total_points_spent`, `update_daily_cash_earned`, `update_daily_points_earned`, `update_last_activity`
- `account_common.move:165` `public fun add_points(account_addr, points)`, `:182` `public fun add_cash(account_addr, cash)`, `subtract_points`, `subtract_cash` — arbitrary writes to `AccountData` balances
- `reward_management.move:672` `public fun award_verification_bonus(account: address)` — no caller check; each call adds `VerificationBonus.bonus_points` (1000) to `account_common` points; repeatable indefinitely
- `account_common::create_signer_for_account(addr)` is also public/unguarded but requires an existing `AccountCapability` resource; none exists at admin (30 resources checked) or at the 10 delegates, and no package module creates/stores SignerCapabilities, so it is not an exploit path here.

`reward_account::get_cash_balance/get_points_balance` use a cache read first; `is_high_throughput_mode()` currently returns `true` so cache writes are bypassed and storage is authoritative. Direct setters still persist to storage (`RewardAccount`) regardless of cache.

### 2.3 What is admin-gated (the conditional dependency)

All coin-moving paths require a privileged signer (primary admin or delegated admin with PERMISSION_REWARDS/ACCOUNTS), so the attacker cannot move coins without that signature:

- `reward_account::claim_rewards<CoinType>(user, admin, points_to_claim, coins, ...)` (`reward_account.move:647`) — verifies `admin_delegation::verify_permission(admin_addr, PERMISSION_REWARDS)`, checks user `points_balance >= points_to_claim`, then calls `reward_management::transfer_coins<CoinType>(admin, user, coins)` (`reward_management.move:553`) which requires `RewardManagement` at `admin_addr` (only primary admin @admin has it) and `coin::withdraw<CoinType>(admin, coins)` from the admin signer's account. It does not enforce any on-chain points→coins ratio; the admin-supplied `coins` parameter is the payout amount.
- `reward_tracking::convert(admin, source_account, recipient, value_type, value_amount, coin_type, ...)` (`reward_tracking.move:305`) — admin permission check, deducts user's RewardAccount points/cash via `verification_account::deduct_points/cash` (which asserts primary @admin), then `reward_management::transfer_coins<AptosCoin>(admin, recipient, coin_amount)`.
- `reward_tracking::direct_admin_transfer_coins<CoinType>(user, admin, receiver, coins_to_transfer, points_amount, cash_amount, ...)` (`reward_tracking.move:1015`) — admin permission check; subtracts user points/cash and transfers coins from admin to receiver.
- `reward_management::transfer_coins_generic<CoinType>(admin, recipient, amount)` and `account_common::transfer_coins<CoinType>(admin, to, amount)` — require admin permission; move the admin signer's own coins.
- `reward_tracking::direct_claim_coins` (`reward_tracking.move:1000`) is an empty no-op stub (does not transfer).

`admin_delegation::verify_permission` (`admin_delegation.move:137`) returns true for `@admin` (`0xa9bb...`) or an active `AdminRegistry` delegate with the required permission; `AdminRegistry.delegate_admin` requires the `@admin` signer. No unprivileged role escalation found (public `add_batch_operation`/`update_daily_rewards`/`check_admin_responsiveness` only alter queues/counters of existing admins and never grant permissions; `claim_rewards`/`convert` ultimately require primary `@admin` for the coin transfer).

**Consequence:** any unprivileged user can forge arbitrary `RewardAccount.points_balance` / `cash_balance` / `AccountData` balances on-chain (no cost beyond gas), and the protocol's own on-chain claim/convert functions — or the off-chain rewards backend that settles USDT/coins based on the on-chain ledger — will pay out against forged balances when the privileged admin/off-chain settlement path is exercised. The bug is code-level proven on the deployed source; realization is **conditional** on that admin/off-chain claim settlement.

---

## 3. Attack path (unprivileged actions first; conditional settlement)

1. **Prepare account:** attacker uses any Aptos account with a tiny APT gas balance (~0.01–0.02 APT to create/fund).
2. **(Option A, direct entry points, no module publishing):** call `account_setup::santa_register(attacker, "x")` → self-creates `AccountData` (0 balances), `RewardAccount` (status ACTIVE), profile, `PendingInitialization`, `InitializationData`.
   Then call `event_store::santa_points(attacker, vector[1_000_000_000], vector["e1"], vector[1], vector[1], vector["m"], vector[timestamp_now], "b1")` — one public entry transaction credits 1,000,000,000 points (tier Bronze 100% multiplier; higher tiers multiply later events). Repeat up to default 100 events/day or use one batch of 100 arbitrary values. No admin signature, no attestation, no cap.
3. **(Option B, even simpler, attacker-published module):** publish a ~10-line Move module at attacker address that imports `rewards_system::reward_account` and calls `set_cash_balance(attacker, 10^18)` / `set_points_balance(attacker, 10^18)` / `account_common::add_cash(attacker, 10^18)` / `reward_management::award_verification_bonus(attacker)` repeatedly. No kind of rate limit applies to the setters or repeatable bonus (tests call them 1,000 times).
4. **Request/trigger settlement (conditional dependency):** Santa's claim/convert flow must honor the forged on-chain balance — either (i) the admin/backend co-signs `reward_account::claim_rewards` (admin signer required; user signs as user) / `reward_tracking::convert` / `direct_admin_transfer_coins` with payout coins from the admin account, or (ii) the off-chain rewards BFF/payout rails read the on-chain RewardAccount balance to determine USDT cash-out. The exact privileged actor is the primary `@admin` signer (`0xa9bb...`) for on-chain `claim_rewards`/`convert`, or Santa's off-chain reward backend/admin key for BFF payouts.
5. **Collect:** on the admin-signed path, `claim_rewards` transfers the admin-specified `coins` of `CoinType` from `@admin` to user (bounded by `@admin`'s coin balance); `convert` transfers `AptosCoin` from `@admin` to attacker's recipient. On the off-chain BFF path, payout is bounded by the configured payout rail/caps (the BFF client shows daily caps, KYC thresholds, payout rails; those limits are off-chain and not audited here).

No mainnet transactions were broadcast; the PoC is local Move tests, read-only chain state, and a proposed transaction sequence.

---

## 4. Dynamic reproduction (Move tests against on-chain source at pin)

Harness: `research/campaigns/remaining-defi-categories/waves/wave_63/work/santa-browser/aptos_poc/`.
- `sources/*.move` are the 32 module sources decoded from the on-chain **PackageRegistry** at `0xa9bb...` (PackageRegistry `source_digest 1F91...`; manifest v4.3.0, upgrade 6; on-chain ABI matches).
- `tests/attacker_evil.move` — attacker module `attacker::evil` calling the unguarded public setters / `award_verification_bonus`.
- `tests/exploit_tests.move` — setup creates admin/delegate state via `admin_delegation::initialize_admin_registry` + `system_initializer::initialize_all_components` as the local test admin then attacks as unprivileged attacker.
- Compiled/tested with `aptos 9.6.0` + cached AptosFramework mainnet deps (`--skip-fetch-latest-git-deps`); `aptos move test` output **6/6 PASS**, log `waves/wave_63/work/santa-browser/evidence/aptos-poc-test.log`.

| Test | Result / observed state |
|---|---|
| `test_user_signed_santa_points_mints_arbitrary_points` | attacker self-registers; pre 0 points; calls `santa_points` with 1,000,000,000 points → `RewardAccount.points_balance == 1,000,000,000`; `AccountData.points_balance == 1,000,000,000`; total_points_earned == 1,000,000,000 |
| `test_attacker_module_sets_cash_and_points_directly` | `attacker::evil` calls public setters → cash_balance **999,999,999**, points_balance **888,888,888**, total_cash_earned **777,777,777**, AccountData cash **555,555,555**, points **444,444,444** (all asserted) |
| `test_public_award_verification_bonus_repeatable` | 3 calls by attacker module → AccountData points 3 × 1000 = **3000** (repeatable, no caller check) |
| `test_randomized_arbitrary_points_batch_always_credited` | 100 LCG-generated arbitrary point amounts (up to 1e12 each) in one `santa_points` batch; total credited ≥ expected (tier multiplier applies; asserted) |
| `test_randomized_public_cash_setter_applies_any_value` | 1000 random cash values applied via unguarded `set_cash_balance`; each observed exactly equal to chosen value |
| `test_claim_rewards_requires_admin_permission` (control) | attacker self-claims 1000 points/1000 coins → aborts `permission_denied(1)` = `0x50001` (327681) in `reward_account::claim_rewards`; confirms payout is admin-gated |

Note on equivalence: canonical source is stored on-chain in PackageRegistry and the on-chain module ABI matches all functions/structs (`aptos_modules_abi_summary.txt`); local `aptos move compile` recompiles all 32 modules with aptos 9.6.0. Local compiled `.mv` files are slightly larger than the deployed `eth_getCode` style module bytes (e.g., `admin` 555 → 567 B) and hashes differ due toolchain/metadata/compiler-version drift; we do **not** claim byte-for-byte compile-hash equivalence, only canonical on-chain source + ABI + live view/state equivalence. The PoC executes the recompiled canonical source (tests run against the same module code paths and storage layout); actual live state reads (RewardManagement/AdminRegistry/EventStore/RewardAccount/user sample) were performed directly on Aptos mainnet at the pinned ledger.

---

## 5. Before/after state and economics

**Local PoC before/after (fresh attacker, canonical on-chain source):**

| State | Before | After exploit calls |
|---|---:|---:|
| attacker `RewardAccount.points_balance` | 0 | **1,000,000,000** (santa_points test) / **888,888,888** (setter test) |
| attacker `RewardAccount.cash_balance` | 0 | **999,999,999** (setter test) |
| attacker `AccountData.points_balance` | 0 | **1,000,000,000** / **444,444,444** / **3000** bonus reps |
| attacker `AccountData.cash_balance` | 0 | **555,555,555** |
| `AccountStats.total_points_earned` | 0 | **1,000,000,000** |
| admin / protocol balances | unchanged by these txs | unchanged until admin/off-chain claim signs payout |

**Live protocol economics (observed at pin):**
- On-chain payout treasury: primary admin `0xa9bb...` **0.2970718 APT**; 10 delegates **0.019 APT**; total **0.3160718 APT ≈ $0.1022** at $0.3233/APT; **0 USDT / 0 USDC** on all 11 protocol accounts. No on-chain `RewardManagement.transfer_processed_events`, `total_coins_distributed=0`, `ConversionConfig.supported_coins=[]`.
- Attacker cost: gas only; Aptos base gas ~100 octas/gas, typical entry tx ~few thousand gas (~0.0001–0.001 APT = **$0.00003–$0.0003**), plus optional account creation ~0.01 APT ($0.0032); no capital, no flash loan, no slippage. Direct setter via published module costs one publish (~1 APT? Aptos module publish gas/fee can be higher; typically ~0.1–1 APT depending on package size; alternative no-publish path via `santa_register` + `santa_points` costs cents).
- **Direct on-chain-only outcome if an admin signs `claim_rewards<AptosCoin>`:** max attacker gain ≤ admin APT balance **0.2970718 APT ≈ $0.096**, minus gas; positive net only if a single cheap claim (or repeated small) — ~$0.09 net to attacker, not material. If admin signs with a USDT/other coin the admin account must first hold it (currently 0).
- **Conditional payout pool (the real prize):** the protocol's reward program advertises USDT payouts/claims on Aptos (Aptos Forum / Scribble / IQ.wiki) and the rewards BFF handles off-chain cash_cents/payout rails; if the privileged admin/off-chain claim settlement uses the forged `RewardAccount.points_balance`/`cash_balance` or `santa_points` ledger to compute payout, the attacker can claim up to the admin’s funded coin balance (on-chain `claim_rewards` `coins` parameter/payout config) or the payout rail caps — potentially the entire reward pool. Exact off-chain pool size is not observable on-chain; the on-chain ledger records 86,112 cash events and 27,979 cash users (historical reward volume), but on-chain admin balance is currently only ~$0.10 and dormant since 2026-03-20.
- **Gate (exact):** `claim_rewards`/`convert`/`direct_admin_transfer_coins` require an admin signer with `PERMISSION_REWARDS` (or primary `@admin` for `RewardManagement`/deduct assertions); no on-chain path lets an unprivileged signer move coins. Realization therefore needs (a) the admin/backend co-signing a claim for the inflated balance, or (b) the off-chain BFF/payout rail computing payout from the forged on-chain ledger. There is no on-chain oracle/timing gate; the gate is the privileged/off-chain settlement actor.

---

## 6. Risks / limitations / why confidence is MEDIUM (conditional)

- **Conditional, not immediately executable on-chain:** the forged balances alone do not move APT/USDT; all coin transfer functions are admin-signer gated. Current on-chain state has `ConversionConfig.supported_coins=[]`, no transfer events, no RewardManagement total distribution, admin/delegates hold only ~0.316 APT and 0 USDT/USDC, and on-chain activity stopped 2026-03-20. The live rewards web app uses an off-chain BFF (`api.santabrowser.com/quests/bff/v1`, `/points-conversion/*`, payout rails) whose internal ledger may or may not use the on-chain RewardAccount balances; that link is off-chain and not observable/provable from the chain. Hence confidence **MEDIUM** and conditional classification, not HIGH executable-now.
- **Package upgrade authority:** primary admin `0xa9bb...` is a single Aptos account (authentication_key = address) with `upgrade_policy: compatible`; it can upgrade the 32 modules at will (centralization/admin trust, not permissionless; not counted as an attacker path).
- **Admin delegation:** 10 delegated admins with all five permissions (`0x0102030405`) exist; their private keys/operational security are off-chain and unverified. They have no protocol resources except Account, but `verify_permission` would let them call delegated-admin functions; coin-moving functions still require primary @admin for `RewardManagement`/deduct assertions (`claim_rewards` -> transfer_coins requires exists<RewardManagement>(admin_addr) true only at @admin; `convert` -> deduct_points asserts signer==@admin).
- **Off-chain browser/app/BFF:** browser client code/signing UI, rewards BFF API/payout rails, WalletConnect/wallet keys, and USDT payout rails are off-chain trust boundaries and not audited; a malicious/buggy BFF could itself be exploited or could ignore the on-chain ledger entirely. The browser installer (180 MB Windows/253 MB mac DMG) was not reverse-engineered; no contract addresses appear in the marketing/rewards web bundles (which call only the BFF).
- **Cache:** `reward_account` balance views can read `cache_system` cache if populated; `is_high_throughput_mode()` returns true today so writes bypass cache, but cache read paths and `cache_system::set_cache_entry` (valid-admin-only caller) were reviewed; no unprivileged cache-poison path found (admin is not in `AdminRegistry.admins`, so `is_valid_admin(@admin)` is false).
- **Move source/compiled equivalence:** as noted, source is canonical on-chain PackageRegistry source; local compile toolchain metadata differs, so no byte-for-byte compiled hash claim.
- **Other modules:** admin-gated / no-value modules (admin_delegation, admin_interface, batch_account_updates, compliance_*, dashboard_*, data_*, event_store admin funcs, history_aggregation, load_balancer, monitoring_system, query_helper, rate_limiter admin funcs, rate_monitor, referral_system admin funcs, reward_claims, reward_tracking admin funcs, system_initializer, tier_calculator, user_profile, verification_account) were checked for unguarded value paths; all coin-moving functions require admin; remaining unguarded public functions only affect stats/bonus points/cache (bonus points is included above).

---

## 7. Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_63/work/santa-browser/aptos_poc
~/.local/bin/aptos move test --skip-fetch-latest-git-deps --package-dir .
# 6/6 PASS; log ../evidence/aptos-poc-test.log
```

Source extraction / live state reads are reproducible from:
- `evidence/sources/*.move` (decoded from on-chain PackageRegistry at `0xa9bb...`; see `evidence/aptos_resources_full.json` or `addresses/santa-browser.json` lineage)
- `evidence/aptos_state_summary.json`, `evidence/aptos_live_user_sample.json`, `evidence/aptos_admin_registry_table.json`, `evidence/aptos_admin_ft_balances.json`, `evidence/discovery_notes.md`
- `evidence/aptos-poc-test.log`

---

## 8. Suggested fixes

1. Make all state-mutating helper functions non-public/`public(friend)` or gate them: `reward_account::set_*`, `update_*`, `add_points/add_cash_value/subtract_*`, `account_common::add_*`/`subtract_*`, `reward_management::award_verification_bonus` should not be callable by arbitrary modules/users.
2. Never trust client-supplied `points: vector<u64>` from `santa_points`/`record_batch_points_events_by_user` without an admin-signed attestation/proof or per-event/per-epoch cap; ideally require the backend/admin signature (`record_points_event`) or a commitment/Merkle proof bound to authenticated browsing sessions, with strictly bounded amounts and replay-proof event IDs.
3. Make `award_verification_bonus` one-time per verified account with admin/verification-level authorization.
4. Ensure off-chain BFF/payout rails reconcile against a trustworthy, admin-attested ledger and do not use client-supplied or unauthenticated on-chain points without independent validation.
5. Move package upgrade authority to a multisig/timelock and publish an audit of the finalized modules; add invariant tests for `total_points_earned`, per-epoch caps, and claim bounds.

---

## 9. Falsifier / what would overturn this finding

The finding is confirmed by the deployed on-chain source/ABI and live state. It would be downgraded to a non-extractable accounting bug (and not counted as an extractable finding) if: (a) the deployed module bytecode at `0xa9bb...` is proven to reject `santa_points`/public setters from unprivileged callers (contrary to the decoded source and on-chain ABI), or (b) no privileged/off-chain payout flow ever honors the on-chain `RewardAccount`/`AccountData` balances and the program has permanently abandoned on-chain reward claims so the forged balances cannot be converted to value. Conversely, any admin/off-chain settlement using the forged ledger (a signed `claim_rewards`/`convert` paying against an inflated balance, or a BFF/API payout computed from the forged on-chain balance) realizes the extraction and raises confidence to HIGH/executable.
