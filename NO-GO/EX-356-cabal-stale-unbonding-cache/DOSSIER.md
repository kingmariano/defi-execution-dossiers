# Cabal — stale UnbondingDelegationCache double-count via direct private entry `cabal::claim_unbonded_assets_internal`

**Campaign:** remaining-defi-categories · Wave 46 agent 19 · **No EX number assigned** (parent assigns from EX-01).
**Track / category:** `prediction-launchpad` / Governance Incentives (Token Locker/LP-staking vault component).
**Verdict:** EXTRACTABLE — confidence **MEDIUM** (code path deterministic; timing/liveness/capital gates below).

## Protocol
Cabal is an Initia governance-incentive / liquid-staking and bribe-reward protocol. Its live value lives on **Initia L1** (`interwoven-1`) in a 16-module Move package at `0x53c3f5d8e11844ba3747ebaec1b2d25051574ffbeedc69d72068395991e3ea28`:
- Pool 0: stake xINIT → sxINIT receipt token (sxINIT vault backed by assets_store xINIT).
- Pool 1: stake USDC-INIT DEX LP token (`0x543b35a3…`) → cbl USDC-INIT receipt token (`0xa335e0ff…`), LP tokens delegated to validators via StakePool object `0xe21437026d2c02d709d2b57c492585d5271865d59c930f469b8acdd68f847c5`.
- `pool_router` (module `pool_router`) tracks staked LP, pending unstakes, release amounts, and an `UnbondingDelegationCache` per StakePool.
- `cabal` module handles stake/unstake/claim entrypoints and moves value from `assets_store` (`0x5da01425a5e2afbec849dcb7a47c8b77b96e3fd67192a2536220ab65d8c46714`).

**Chain state pin:** Initia L1 latest block **24,692,814** at **2026-12-16T12:56:45Z** (all three providers `rest.initia.xyz`, `rpc.initia.xyz`, polkachu/keplr report this frozen height/time; chain is halted). Live reads at that block:
- `cabal::get_cabal_tvl()` = **1,245,527.1834152734986882 USD**; pool 1 LP staked value 4,416.08 USD; `get_real_total_stakes(LP)`=15,330.068789 LP raw 15,330,068,789; **`get_real_total_unbonding(LP)`=4,957,707.895735 LP raw 4,957,707,895,735** (cached unbonding entries; completions 2026-12-20/23/29, 2027-01-01/04); `assets_store` LP balance **4,704.556402 LP raw 4,704,556,402**.
- `cabal_token` cbl LP total supply **8,094,299,897 raw**; `ModuleStore.unstaked_pending_amounts[1]` = 1,000,010 raw shares; **`unstaked_release_amount[1]` = 2,723,835,118,736 raw shares**; LP share price from cache = 4,957,707.895735 LP / 2,723,835.118736 shares ≈ **1.8201 LP/share**, new stake conversion 8.095e9/(15.330e9) = 0.5281 shares/LP; `get_lp_token_value_in_usd(1e6)` = **0.2880662158858287 USD/LP**.
- Unbonding cache entries decoded from StakePool `0xe214…` resource: 4,836,582,102,014 (complete 2026-12-20T04:20:05Z), 121,109,619,971 (2026-12-23T04:30:10Z), 37 (2026-12-29), 37 (2027-01-01), 16,173,676 (2027-01-04); sum = 4,957,707,895,735 raw LP.

## Addresses
| Role | Address |
|---|---|
| Cabal Move package (16 modules, core) | `0x53c3f5d8e11844ba3747ebaec1b2d25051574ffbeedc69d72068395991e3ea28` |
| assets_store (xINIT + LP custody) | `0x5da01425a5e2afbec849dcb7a47c8b77b96e3fd67192a2536220ab65d8c46714` |
| reward_store | `0xab54ad594dfe66867a343ab60060c02ffe2d5edf35208b3eff24b7d9f52e1d8` |
| commission_fee_store | `0x93c6a08f23610606a858781e3951fc15e3a0814ecd3809660b20e74889be9d59` |
| resource_account (manager/roles) | `0x9ad70a37073c3caaf65c8ab76f08f654d89c463cf24e278eda423d143b94b055` |
| LP StakePool object (pool 1, UnbondingDelegationCache) | `0xe21437026d2c02d709d2b57c492585d5271865d59c930f469b8acdd68f847c5` |
| USDC-INIT LP stake token metadata | `0x543b35a39cfadad3da3c23249c474455d15efd2f94f849473226dee8a3c7a9e1` |
| cbl USDC-INIT receipt token metadata | `0xa335e0ffb9c3a5ed0d0fb33f0faa0caed9091128d4ea3f93c452446f6f7ad73b` |
| xINIT / sxINIT metadata | `0x979ee341…` / `0x8e72bfc8…` |
| Module publisher multisig_v2 account | `0x4256ce3575fd773c11b8d9325de2c4b44621859d` (bech32 `init1gftuu4r4l4mncydcmye9mckyk3rzrpvakw54su`) |
| Protocol manager | `0xdfab44a74c4312098596306bc27575fbe4fa6d2` |

## Bug
`cabal::claim_unbonded_assets_internal` is declared **private visibility with `is_entry: true`** (verified from on-chain ABI in `work/cabal/evidence/cabal.abi.json`):
```
claim_unbonded_assets_internal: visibility "private", is_entry true, params ["&signer","vector<u64>"]
```
Initia's Move VM entrypoint enforcement checks only `func.is_entry()` (`movevm crates/vm/src/session.rs:68`, `if !func.is_entry() { ... }`); visibility is not checked for MsgExecute. Therefore an ordinary account can call this private entry directly through `/initia.move.v1.MsgExecute` with its own signer, bypassing `cabal::claim_unbonded_assets`.

The public wrapper `cabal::claim_unbonded_assets(p0, indices)` first queues `pool_router::update_all_unbonding_delegation_cache(metadata)` for the selected entries' metadata (refreshing `UnbondingDelegationCache` from Cosmos staking query, removing entries whose unbonding has completed) and then queues `claim_unbonded_assets_internal`. The internal function itself performs **no cache refresh**:
```
entry fun claim_unbonded_assets_internal(signer, indices):
  ... matching indices, reverse, check len ...
  for each index:
    entry = remove(unbonding_entries, idx)
    assert(now > entry.release_time)
    if entry.metadata != x_init_metadata:
      fa = pool_router::withdraw_assets(entry.metadata)       // sweeps ALL already-unbonded LP held by StakePool signer into assets_store
      deposit(assets_store, fa)
      total = primary_fungible_store::balance(assets_store, metadata)
            + pool_router::get_real_total_unbonding(metadata)  // reads STALE cache
      payout = total * entry.amount / unstaked_release_amount[pool_index]
      unstaked_release_amount[pool_index] -= entry.amount
    else payout = entry.amount
    transfer(assets_store -> signer, payout)
```
Because `withdraw_assets` moves completed unbonding LP into `assets_store` while the stale `UnbondingDelegationCache` still reports the same LP via `get_real_total_unbonding`, the completed LP is counted **twice** in `total`. Payout is inflated proportionally; the excess is taken out of `assets_store`, diluting other release claimants.

Related invariant break: unless `pool_router::update_unbonding_delegation_cache` is explicitly called between unbonding completion and the claim, the cache entry remains forever (the public claim path is the only routine refresher). `update_unbonding_delegation_cache` / `update_all_unbonding_delegation_cache` are public entrypoints and `update_unbonding_delegation_cache_internal` is a private entry with no auth, so an attacker can deliberately populate the cache while their own unbonding is in flight (public entry) and then simply never refresh after completion.

## Path / trigger
1. Attacker obtains LP tokens (e.g., buys/provides USDC-INIT LP on the Initia DEX) and calls `cabal::stake_asset(pool=1, amount)` (or `router::deposit` into cbl LP).
2. Calls `cabal::initiate_unstake(pool=1, shares)`; shares burned, `unstaked_pending_amounts[1] += shares`, an `UnbondingEntry { metadata: LP, amount: shares, release_time: now + 2,160,000 }` is recorded in attacker's `CabalStore`.
3. Anyone calls `cabal::batch_undelegate_pending_lps()` after the 3-day cooldown; it queues `process_lp_undelegate` which unbonds LP via `MsgUndelegate` (`pool_router::unlock`) and moves the attacker's shares from pending to `unstaked_release_amount[1]`.
4. While the unbonding is in flight, attacker calls public `pool_router::update_all_unbonding_delegation_cache(LP_META)`; the queued internal cache update stores current `UnbondingDelegation` entries (including attacker's) in `UnbondingDelegationCache`.
5. After the chain unbonding period (~25 days) completes and LP is returned to the StakePool account (`0xe214…`), with no refresh/claim in between, attacker calls **`/initia.move.v1.MsgExecute`** directly targeting module `cabal` (address `0x53c3…`) function `claim_unbonded_assets_internal` with sender = attacker, args `[vector<u64> indices]`. This bypasses the cache-refresh wrapper.
6. Internal function: `pool_router::withdraw_assets(LP_META)` sweeps all completed LP (old cache batches + attacker's) into `assets_store`; `total = assets_store_balance + get_real_total_unbonding(LP_META)` double counts completed entries; attacker is paid `total * X / (R_old + X)` LP. Because payout ≤ assets_store after sweep whenever `X ≤ R_old`, transfer succeeds and attacker receives ~2× their pro-rata claim; remaining release holders lose the excess.

**Pre-existing holders:** at the pinned state, several `CabalStore` entries already have long-matured `release_time`s (e.g., manager address `0xdfab…` entries with `release_time` 1768658347), and existing release shares `R_old=2,723,835,118,736` raw shares with cached unbondings completing 2026-12-20/23. If the chain resumes after 2026-12-23, any holder of a matured entry can execute step 5 directly (no 25-day wait) while the cache is still stale from the pinned state, immediately extracting from the other release holders.

## Before / after state (for attacker `X = R_old` example; exact values in `work/cabal/evidence/exploit_model_output.json`)
- Pinned (block 24,692,814): assets_store LP = `4,704,556,402` raw; cache unbonding LP = `4,957,707,895,735` raw; `R_old` = `2,723,835,118,736` raw shares; LP share price ≈ 1.82012 LP/share; LP price $0.288066/LP; `get_estimate_unstake_amount(1, 1,000,000)` = 1,893,699 LP raw.
- Attacker chooses `X = R_old = 2,723,835,118,736` raw shares (~$1.486M LP at 1.894 LP/share cost: `5,158,126,347,365` raw LP ≈ $1,485,882). After stake/unstake/batch/cache populate and completion (with no refresh/claim by others):
  - `assets_store` after `withdraw_assets` sweep = `4,704,556,402 + 4,957,707,895,735 + 5,158,126,347,365 ≈ 10,120,538,799,501` raw LP.
  - stale cache total = `4,957,707,895,735 + 5,158,126,347,365 = 10,115,834,243,099` raw LP.
  - `total` = **20,236,373,042,600 raw LP** (2× actual reserves).
  - claim denominator `R_old + X = 5,447,670,237,472`; attacker fraction 0.5; payout = **10,118,186,521,300 raw LP (≈ $2.914M)** ≤ assets_store, transfer succeeds; remaining assets `2,352,278,201` raw LP (≈ $678) left for all other release holders who were owed ~`4,957,707,895,735` raw LP.
  - **Attacker cost** ≈ `5,158,126,347,365` raw LP ≈ **$1,485,882**; **payout** ≈ **$2,914,708**; **net profit ≈ 4,960,060,173,935 raw LP ≈ $1,428,826** (minus gas, swap/slippage, capital cost of locking ~$1.49M for ≥25 days + 3-day batch cooldown). Smaller X scales down linearly (e.g., X=10% of R_old → ~$143k profit with ~$149k capital) so long as X ≤ R_old; X>R_old fails transfer because payout exceeds assets_store.

## Economics / gates
- **Timing/liveness gate:** pinned chain is halted at 2026-12-16T12:56:45Z and cached completions are 2026-12-20/23+; exploit requires the chain to resume and ≥1 completed cached unbonding entry still in stale cache. A fresh attacker needs ~25-day unbond (2,160,000 s) + ≥3-day batch cooldown before their entry is matured; pre-existing matured entries can trigger immediately on resume.
- **Race/cache gate:** no normal claim or public `update_all_unbonding_delegation_cache(LP_META)` may execute between unbonding completion and attacker's direct private-entry call, otherwise the cache refreshes and double count disappears (claim becomes fair or reverts if payout > assets_store). Attacker controls their own cache population before completion and must win the first-claim race.
- **Capital gate:** ~$1.49M LP for max extraction (or proportional capital for smaller X), locked ≥25 days; no flash loan possible; slippage from acquiring/providing LP and selling profit LP applies; gas negligible (Initia gas). Net positive for any X up to R_old with enough liquid assets_store; max profit ≈ $1.43M.

## PoC / evidence
- `waves/wave_46/work/cabal/evidence/exploit_model.py` and `exploit_model_output.json` — deterministic model using exact pinned state values, with assertions `transfer_succeeds` and `profit_lp_raw > 0`; output above.
- `waves/wave_46/work/cabal/evidence/cabal.abi.json` + `cabal_initia_modules.json` — proves `claim_unbonded_assets_internal` `visibility:"private"`, `is_entry:true`; `cabal_mod_res.json` — unstaked_release/unstaked_pending/cache/treasury fields; `module_hashes.json` — on-chain module code hashes; `decompiled/cabal.mv.move`/`pool_router.mv.move` — decompiled deployed code.
- Initia `movevm` session.rs (crates/vm/src/session.rs:68) entry check only `func.is_entry()`, not public visibility — direct MsgExecute reachability.
- Reproduction (read-only): call REST views at latest block (`get_real_total_unbonding`, `get_real_total_stakes`, `get_pool...`, `uniswap` balances via `0x1::primary_fungible_store::balance`) and run `exploit_model.py`; to execute live requires the described txs and chain resume (do not broadcast; model only).

## Risks / limitations
- Initia L1 chain is currently halted; exploitation cannot occur until block production resumes, and a fresh attacker cannot create a matured entry under frozen block time. Pre-existing matured entries (observed in manager CabalStore etc.) can exploit immediately after resume if cache is stale.
- Cabal-1/Strat-1 L2 endpoint blockers documented in `addresses/missing/cabal.md`; their historical vaults could not be verified (not included in this finding).
- Confidence MEDIUM because of timing/cache-race/capital gates and because live transaction execution was not broadcast (read-only rule). The code path and accounting inconsistency are deterministic.
- Privileged roles (manager `0xdfab…`, multisig publisher, upgrade policy COMPATIBLE, pause) are out of scope trust boundaries; the bug is reachable by any unprivileged signer owning a matured UnbondingEntry.

## Falsifier
The verdict would be overturned by: (a) Initia `MsgExecute` rejecting a `visibility:private, is_entry:true` function call from an ordinary signer; or (b) `claim_unbonded_assets_internal` refreshing `UnbondingDelegationCache` before `get_real_total_unbonding` (or `withdraw_assets` not sweeping completed LP into assets_store); or (c) all cached unbonding completions / release holders being refreshed/claimed before any direct call so `R_old=0` (then own-entry double count yields payout > assets_store and reverts). Conversely observing a direct call pay `total = assets_store + stale_cache` more than pro-rata actual reserves confirms it.
