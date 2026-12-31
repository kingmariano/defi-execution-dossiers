# GODL protocol — unlocked `StakeV2` deposit (no minimum hold after commit 25a627e) enables JIT capture of buyback/gold staker distributions (`godl-protocol-jit-unlocked-stake`)

- **Protocol:** GODL protocol (Solana, DefiLlama category `Gamified Mining`, track `nft-gaming`)
- **Target:** `godl-protocol` (queue rank 2042, wave 41, agent 22)
- **Verdict / confidence:** `EXTRACTABLE` / `HIGH`
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **Chain:** Solana mainnet only
- **Program:** `mineWsRs2Rmw2jPMkVbgAbDjV1E23yQ8TEodaX3iza4` (upgradeable BPFLoaderUpgradeable, ProgramData `EpjVg7EaB3ehPnKqyzBdspPL4CVBEpAAHLmSAf4U9bFT`, upgrade authority `3sPEBsgaoPFNFMUEGxqMFtvvvAYhCSbFDNiW6jSNqfYR`, last deployed slot 483411089)
- **Source equivalence:** deployed commit `25a627e02507ed3e373d3beb9c11d19db28cb0a5` — `verify.osec.io/status/mineWs...` returns `is_verified: true`, `on_chain_hash == executable_hash == 93bb0c8995468f64746bdc8a10a5d88b6f788a515cc424e92f2f669ea2b921c7`, `commit: 25a627e…`
- **Pinned live snapshot:** Solana slot **486,931,066** (board round 506165, start slot 486934500, end slot 486934755) at account reads in `evidence/godl_onchain_accounts.json`

## Affected instruction paths

| Instruction | Source | Behaviour |
|---|---|---|
| `DepositV2` | `program/src/stake_v2/deposit_v2.rs` | Accepts `lock_duration == 0` (checked only `0 <= d <= MAX_LOCK_DURATION`); creates `StakeV2` with `multiplier = stake_multiplier(0) = 1e9` (1x), `created_at = clock.unix_timestamp`, `rewards_factor = treasury.stake_rewards_factor`; immediately adds full balance weight to `treasury.total_staked` |
| `WithdrawV2` | `program/src/stake_v2/withdraw_v2.rs` | Unlock check is `clock.unix_timestamp < stake.created_at + stake.lock_duration.max(0)` only (no minimum hold); for lock 0 a withdrawal succeeds in the same slot |
| `ClaimYieldV2` | `program/src/stake_v2/claim_yield_v2.rs` | Settles `stake.rewards` from `treasury.stake_rewards_factor` |
| `Bury` / `BuryTokens` | `program/src/admin/bury.rs`, `bury_tokens.rs` | `Treasury::distribute_buyback` adds `shared=10% of purchase` to `stake_rewards_factor` for the whole current `total_staked` weight |
| `BuyGold` (PreBuyGold+Bury pair path) | `program/src/gold/buy_gold.rs` | `GoldVault::distribute_swap` splits the XAUt0 output by `config.staged_stake_lamports / sol` and adds the staker share to `GoldVault.stake_factor` using the current `treasury.total_staked` weight; `StakeV2::sync_stake_gold` then lets the attacker claim the accrued XAUt0 |

Commit `292dd2fb7b401b85d2adb8f7d107153d72736c19` added a 7-day `MIN_STAKE_HOLD` specifically to stop "an unlocked deposit [entering] just before a distribution and [leaving] straight after". The deployed HEAD commit `25a627e02507ed3e373d3beb9c11d19db28cb0a5` **removed `MIN_STAKE_HOLD` and `StakeV2::unlock_at()`** ("Remove the 7-day minimum stake hold … Withdrawals follow only the position's lock again, as in 588825b"), reopening the JIT path on the deployed program.

## Live state (pinned slot 486,931,066)

Decoded from raw program accounts (`evidence/godl_onchain_accounts.json`):

| Account | Value |
|---|---|
| `Treasury.total_staked` (weighted units; 1 GODL = 1e11 grams) | `137,541,967,396,203,243` = **1,375,419.674 weighted GODL** |
| `Treasury.balance` (SOL collected for buy-bury) | `518,228,390` lamports = **0.51822839 SOL** |
| `Treasury.total_unclaimed` (unrefined miner GODL) | `53,842,427,694,636,320` grams = **538,424.277 GODL** |
| `Treasury.total_refined` (claim-fee proceeds) | `20,918,649,772,989,140` grams = **209,186.498 GODL** |
| `SolMotherlode.amount` | `46,085,853` lamports = **0.04608585 SOL** (next gold swap input; config `stake_gold_lamports = 7,680,976`) |
| `GoldVault.stake_outstanding` | `129,740` XAUt0 base units (**0.129740 XAUt0**, 6 decimals) |
| `GoldVault.total_sol_swapped` lifetime | `787,142,533,954` lamports = **787.14 SOL** swapped into XAUt0 reward distributions |
| `GoldVault.total_xaut_distributed` / `total_xaut_claimed` | `18,379,282` / `16,145,594` base units (18.379282 / 16.145594 XAUt0) |
| `Config` | admin `ADMNSvs92hkmCSVT3zik6e22z7AtzQ5XDGrUuKPPf9wr`, bury `BURYidVvq6XSnn8xomnZjctA4ubdp9REE6t13S5J4Qyp`, fee `7Y7E5QpdQeqAAqjPPMhZRdTF97bcNH6oULMcyvqGzH7k`, swap `JUP6Lkb…`, var `4BjXiV5…`, stake_gold_round 494130 (already started, immutable schedule) |
| `OtcTreasury` | `sol_balance = 40,000,000,000` lamports (40 SOL), `godl_balance = 426,085.135 GODL` |
| GODL mint supply | `180,648,214,996,620,549` grams = **1,806,482.14996620549 GODL** (max 2,100,000) |
| Market price (2026-12-28) | GODL **$0.3845416537** (Coingecko/GeckoTerminal `godl-2`), SOL **$58.72**, XAUT **$3,587.18** |

Token accounts: treasury GODL ATA is created from treasury PDA; GoldVault uses WSOL and XAUt0 (`AymATz4TCL9sWNEEV9Kvyz45CHVhDZ6kUgjTJPzLpU9P`) ATAs; the program's `Bury`/`BuyGold` CLI flow polls the treasury/SOL motherlode balances every 30s / 60s (`cli/src/commands/swap.rs` `POLL_INTERVAL=30s`, `MANUAL_POLL_INTERVAL=60s`, `CHEST_AMOUNT_BPS=1000` = 10% warchest; `execute_bury` bundles `pre_bury` + `bury`; `execute_buy_gold` bundles `pre_buy_gold` + `buy_gold`).

## Bug and trigger

1. `DepositV2` does not require any minimum lock or minimum holding period. A depositor can create a new `StakeV2` with `lock_duration = 0`, multiplier `1x`, and `created_at = now`.
2. The deposit records `rewards_factor = treasury.stake_rewards_factor` **before** adding the deposit's weight to `treasury.total_staked` (the deposit increases `total_staked` immediately).
3. When the bury authority next calls `BuryTokens` (or `PreBury`+`Bury`), `Treasury::distribute_buyback` credits `shared = 10% of the GODL bought` to every current weighted stake via `stake_rewards_factor += shared / total_staked`. The JIT stake was present for that moment and receives `shared * attacker_weight / (total_staked)`.
4. The attacker calls `WithdrawV2` in the same slot: `clock.unix_timestamp == created_at`, `lock_duration == 0`, so `clock.unix_timestamp < unlock_at` is false. `WithdrawV2` succeeds, returning the full principal; `ClaimYieldV2` transfers the captured `rewards`.
5. The identical pattern applies to staker XAUt0 gold rewards: `BuyGold` (or `PreBuyGold`+`BuyGold`) distributes the staked portion using `treasury.total_staked`; `StakeV2::sync_stake_gold` snapshots the pre-deposit factor and credits the attacker on exit; `ClaimStakeGold`/`ClaimGold` withdraws the captured XAUt0.
6. **Trigger timing gate:** the distribution is initiated by the bury authority, not permissionlessly. The bot/operator thresholds and polling intervals are visible in `cli/src/commands/swap.rs` (`bury-listen`: 30s poll and `threshold = amount_sol + 0.1 SOL`; `manual-bury-listen`: 60s poll on treasury GODL balance; `buy-gold-listen`: balance/motherlode threshold). The operator's pending balances are public on-chain (`treasury.balance = 0.518 SOL`, `sol_motherlode.amount = 0.046 SOL`), so an attacker watches for the threshold crossing (or front-runs `PreBury`/`Bury`/`BuyGold` with same-slot ordering) and enters immediately before the distribution transaction, then exits immediately after. For `Bury`/`BuyGold` the CLI sends `pre_*` and swap in one transaction, so the only intra-block window is transaction ordering; for `manual-bury-listen` the entire `BuryTokens` action occurs on the 60s poll after the threshold is crossed. This is a timing gate, not a missing proof: the JIT capture itself is deterministic once the entry is ordered before the distribution.

## PoC

- Test source: `research/campaigns/remaining-defi-categories/waves/wave_41/work/godl-protocol/source/godl-program/program/tests/jit_unlocked_stake.rs`
- Test name: `test_unlocked_stake_jit_captures_buyback_distribution`
- Log: `research/campaigns/remaining-defi-categories/waves/wave_41/work/godl-protocol/evidence/jit_test_local.log`
- Execution: `cargo test -p godl-program --test jit_unlocked_stake -- --nocapture` (built/executed locally from the verified source commit under `flock /tmp/phase6-heavy-1.lock`, because GitHub Actions run **52260210148** (`poc-jit`) failed before job start with the exact annotation: *"The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings"*; no steps ran, no artifacts). Local result: **1 passed; 0 failed**; log shows `Shared 10000 GODL (manual bury)`, `Withdrawing 5000 GODL`, `Claiming 8333.33333333332 GODL`.

Test scenario (deployed source/executable equivalence above):

1. Incumbent staker `alice` holds 1,000 GODL at 1x (seeded canonical StakeV2).
2. Attacker `mallory` deposits 5,000 GODL via `DepositV2(id=1, amount=5,000 GODL, lock_duration=0)`; account created with `lock_duration=0`, `multiplier=SCALE` (1x), weight `5,000 GODL`, `treasury.total_staked` becomes `6,000 GODL`.
3. Admin (config `bury_authority` in the test) calls the real deployed `BuryTokens(100,000 GODL)` handler; `Shared 10,000 GODL` raises `stake_rewards_factor`.
4. Attacker calls `WithdrawV2(id=1, 5,000 GODL)` in the same slot (test clock never advanced): **succeeds** (no `StakeLocked`), balance returns to 0 and principal is restored.
5. Attacker calls `ClaimYieldV2(id=1, u64::MAX)`: receives **8,333.33333333332 GODL** (log line) — the attacker captured ~83.3% of the 10,000 GODL staker distribution with a 5,000 GODL unlocked stake held only around the distribution.
6. Incumbent alice's pending reward is diluted from 10,000 GODL (alone) to ~1,666.666 GODL (`alice_pending` assertion in the test); the harness also asserts the `total_staked == Σ weighted_units` invariant after withdrawal.

The test directly calls deployed instruction handlers using the same on-chain program code (`solana-program-test` native processor built from the commit whose hash matches the deployed program on `verify.osec.io`); no model-only formula is used.

## Economics (live-state math)

- **GODL buyback leg:** `bury-listen`/`manual-bury-listen` buys GODL with treasury SOL. With current `Treasury.balance = 0.51822839 SOL`:
  - `execute_bury` sends `chest_amount = 10%` to warchest and swaps `bury_amount = 0.9 * 0.51822839 = 0.466405551 SOL`.
  - At SOL $58.72, `bury_amount = $27.385`; at GODL $0.38454, that buys ~71.22 GODL; stakers' 10% share is **~7.122 GODL ≈ $2.739**.
  - For a generic 1 SOL operator `bury` call: swap input 0.9 SOL (after 10% chest) buys `0.9 * (58.72/0.38454)=137.4 GODL`; stakers' 10% share = **13.74 GODL ≈ $5.28**.
  - Attacker capture per event with deposit `X` and live baseline weighted stake `W=1,375,419.674`: `capture_fraction = X / (W + X)`; attacker profit = `7.122 GODL * capture_fraction` (scaled with the actual event size). For an existing holder of 100,000 GODL (`$38.5k`), `X/(W+X)=6.78%` → `$0.186` per current 0.518-SOL event with zero entry slippage and same-slot exit; for 1,000,000 GODL → `42.10%` → `$1.15` per event. The attacker's only costs are Solana transaction fees (~5,000 lamports per signature, plus account/ATA rent which is recovered by `CloseStakeV2`; ~$0.0005 per action) — **net positive** whenever a distribution occurs; the attacker can scale by compounding the same JIT pattern on every buyback/gold distribution. Because the attack requires GODL capital at the moment of distribution, the gate is **capital + timing** (existing GODL holder or flash/borrowed GODL), not a missing step; a holder who would otherwise keep GODL liquid can extract yield that would otherwise accrue to locked stakers.
- **Gold leg:** `BuyGold` swaps `sol_motherlode`/staged SOL to XAUt0 and gives `stake_gold_lamports / sol` of the output to stakers (`SOL_MOTHERLODE_BPS = 120`, `STAKE_GOLD_BPS = 20`; currently 1/6 = 16.67% of the 0.2% staker portion; `config.stake_gold_round = 494130` active). With current `sol_motherlode.amount = 0.04608585 SOL`, gross swap value is `$2.706`; staker share is `0.0001255 XAUt0 ≈ $0.450`; an attacker with the same `X` captures `X/(W+X)` of that and exits same-slot; lifetime `total_sol_swapped = 787.14 SOL` shows the cumulative staker XAUt0 pool (≈3 XAUt0 / ~$10.8k historically distributed to stakers, with `stake_outstanding=0.12974 XAUt0` currently accrued), so JIT capture scales with future gold buys too.

The 7-day `MIN_STAKE_HOLD` added in commit `292dd2f` would have blocked the exit (`StakeLocked`), which is exactly why its removal in deployed commit `25a627e` reopens the extraction.

## Risks

- Honest locked stakers are diluted by an attacker who bears no lock commitment; staker reward accounting (`total_staked` weighted) has no time dimension, so every `Bury`/`BuryTokens`/`BuyGold` event is JIT-able.
- No admin/privileged key is compromised; only public instructions `DepositV2`, `WithdrawV2`, `ClaimYieldV2`, `ClaimStakeGold` are used by the attacker. The only trigger is a visible pending distribution/threshold and capital.
- If the operator uses only `DepositGold` (which currently calls only `distribute_miners`, not `distribute_swap`, so stakers get nothing), the staker leg of that manual route is zero; the Bury/GODL leg and `BuyGold` swap leg remain exposed. The `buy_and_stake` 90-day locked positions are unaffected as JIT vehicles (they cannot withdraw), but they are diluted by the attacker's share.

## Reproduction

```bash
# 1. Read-only live state / program equivalence
curl -s https://verify.osec.io/status/mineWsRs2Rmw2jPMkVbgAbDjV1E23yQ8TEodaX3iza4
# returns is_verified=true, commit=25a627e…, hash=93bb0c89…
# 2. Build and run deployed-source PoC (from workdir; <60s execution after build, local heavy fallback)
cd research/campaigns/remaining-defi-categories/waves/wave_41/work/godl-protocol/source/godl-program
flock /tmp/phase6-heavy-1.lock -c 'cargo test -p godl-program --test jit_unlocked_stake -- --nocapture'
# expected: test_unlocked_stake_jit_captures_buyback_distribution ... ok
```

## Falsifier

A live mainnet submission of the sequence `DepositV2(lock_duration=0)` → `BuryTokens`/`Bury` distribution → `WithdrawV2` in the same slot that reverts with `StakeLocked` (or a deployed program upgrade adding a minimum hold/lock enforcement), or a reward factor that does not include the freshly deposited unlocked stake, would overturn this finding. At the pinned deployed program and state the test log above shows the opposite (withdraw and claim succeed and capture 8,333.33 GODL from a 10,000 GODL distribution).
