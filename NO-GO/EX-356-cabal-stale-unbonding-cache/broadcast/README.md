# EX-356 Cabal stale `UnbondingDelegationCache` double-count — guarded package (Initia L1)

**Verdict: NO-GO (`no_go`, confidence MEDIUM) at pinned Initia block 24,693,849 / 2026-12-29T14:14:31Z.**
This folder is complete and auditable for the path, but **do not broadcast**: the L1 is halted/stale and the exploit requires 25 days of uninterrupted block production plus zero LP-cache refreshes. The dry-run exits 2 with the exact blocker.

## What the path would do (if L1 resumed and cache stayed stale)

`cabal::claim_unbonded_assets_internal` is `visibility: private, is_entry: true` (fresh on-chain ABI `evidence/initia_state.json`). Initia MoveVM dispatches MsgExecute entry functions by `is_entry` only; an ordinary signer can call it directly with its own `&signer`, bypassing the public wrapper `cabal::claim_unbonded_assets` that first refreshes `pool_router::UnbondingDelegationCache`. The internal function calls `pool_router::withdraw_assets(LP)` (sweeping all completed LP held by the StakePool signer into `assets_store`) and computes:

`total = assets_store_LP_balance + pool_router::get_real_total_unbonding(LP)` (stale cache), then pays `total * entry.amount / unstaked_release_amount`.

At pin: stale cache `O = 4,957,707,895,735` raw LP; `assets_store_LP = 4,704,556,402`; `unstaked_release_amount[1] = 2,723,835,118,736` raw shares; `totalShare supply = 8,094,299,897`, pending `1,000,010`, `get_real_total_stakes = 15,330,068,789` raw LP; `shares_per_lp = 0.5280667698509438`. Old cache entries completed 2026-12-20/23/29, so they are *already* completed and sitting at the StakePool; the L1 halt froze the cache stale. A fresh attacker can stake LP, call `initiate_unstake`, call `batch_undelegate_pending_lps` (last undelegate 1797225006 + 3d elapsed), wait 25 days (`release_time = now + 2,160,000 s`; Cosmos unbonding 1,814,400 s = 21 days), then call the private entry directly and capture a share of the double-counted stale `O`. **Any** public LP claim/cache refresh in the 25-day window replaces the cache with current Cosmos unbonding (dropping completed `O`) and destroys the upside (and can cause the attacker to lose the LP cost).

At fresh LP price $0.338081334 per 1e6 raw LP: with `X = 780,975,931` shares costing `1,478,934,058` raw LP (**$500.00**, under budget) and cache `O` never refreshed for 25 days, expected gross profit ≈ **$461.47**; minimum for ≥$5 profit is `X = 8,459,450` shares / `16,019,659` raw LP = **$5.42**. At max `X = R_old = 2,723,835,118,736` shares (cost 5,158,126,347,364 raw LP = **$1,743,866**), max live-achievable profit (no cache refresh, own entry *not* in cache) ≈ **$804,971**. Dossier's $1,428,826 assumed cache included both old `O` and attacker's own entry, which is impossible now because old entries already completed before any new refresh. If the attacker refreshes the cache to include its own entry, max profit collapses to ≈ **$800.73** on ~$1.74M capital (uneconomic).

## Why the verdict is NO-GO / decisive blockers

1. **Initia L1 is halted.** Latest block is **24,693,849** at **2026-12-29T14:14:31.608612604Z** (`0x4306ce56d21c3be2913203b851a8c0e70cc2d2665fc8fe9da6cf1d1f1a55e10a`); at check time it was **56,000+ seconds (~15.6 h) stale**. The L1 initially halted 2026-12-16 at block 24,692,814; it produced 1,034 empty/decode-failed blocks on 2026-12-29 12:58–14:14 UTC, then stopped again. No transaction can be included while halted, and a 25-day lock cannot mature.
2. **Sunset/migration.** Initia Foundation forum post `2026-12-29T14:09:51Z` ("Initia L1 Sunset and Migration of INIT and Other Assets to Ethereum") says the L1 and all six rollups remain halted following the Dec 16 exploit and proposes sunsetting L1; migration snapshot for Initia L1 is block **24,692,814 (2026-12-16T12:56:45Z)**, before any new attacker position, with Ethereum claims aimed end of January 2027. A fresh Cabal position cannot be created or claimed.
3. **Cache-race / victim inaction.** Even if L1 resumed, existing holders of `R_old = 2.7238M` shares (~$1.68M LP at fresh price) have already-matured pool-1 entries; one public claim or permissionless `update_all_unbonding_delegation_cache(LP_META)` during the attacker's 25-day wait drops `O` from the cache. The attacker cannot repopulate the cache with `O` because those Cosmos unbondings are already completed; any refresh returns only active/future entries (`16,173,713` raw LP plus the attacker's own p3). The small-cap edge is therefore contingent on 25 days of no refresh by anyone.
4. **Large-cap refresh path uneconomic.** Own-entry-only double count gives at most ~$800.73 profit on ~$1.74M locked 25 days (ROI ~0.046%, before slippage/price risk/capital cost). Dossier's $1.49M capital gate for max extraction is also stale: fresh LP price is $0.338 (not $0.288) and max no-refresh profit is $804,971, not $1.43M.
5. **Fresh attacker cannot exploit pre-existing matured entries.** Matured entries exist only in their owners' `CabalStore` (e.g. manager `0xdfab…` has a pool-1 entry of 1,000,000 raw shares with `release_time 1769436000`); the function borrows `CabalStore` at the signer's own address, so an outside attacker cannot claim them.

## Exact addresses

| Role | Address |
|---|---|
| Cabal package (16 modules) | `0x53c3f5d8e11844ba3747ebaec1b2d25051574ffbeedc69d72068395991e3ea28` |
| assets_store | `0x5da01425a5e2afbec849dcb7a47c8b77b96e3fd67192a2536220ab65d8c46714` |
| LP metadata (USDC-INIT) | `0x543b35a39cfadad3da3c23249c474455d15efd2f94f849473226dee8a3c7a9e1` |
| cbl LP receipt metadata | `0xa335e0ffb9c3a5ed0d0fb33f0faa0caed9091128d4ea3f93c452446f6f7ad73b` |
| LP StakePool (UnbondingDelegationCache) | `0xe21437026d2c02d709d2b57c492585d5271865d59c930f469b8acdd68f847c5` |
| xINIT metadata | `0x979ee341ad65efb486ed1b68b060e6a97cdd6bec9014c62aa1fc3563933daa4a` |
| sxINIT metadata | `0x8e72bfc8d55d9705e4cea82ddb68ad84e5b7a16ec4ef4bb0d3c95bf729569fb` |
| Initia DEX LP pair (account id = LP metadata) | pool_info at block 24693849: USDC 712,090,081,866 raw / INIT 16,942,532,373,139 raw / total_share 12,351,215,396,592 |

## Env vars (names only; never write keys into files/commands)

| Env | Purpose |
|---|---|
| `INITIA_REST_URL` | REST base, default `https://rest.initia.xyz` (fallback `https://initia-api.polkachu.com`) |
| `INITIA_RPC_URL` | RPC node used for broadcast, default `https://rpc.initia.xyz` |
| `INITIA_MNEMONIC` | Mnemonic for the fresh attacker account (only read by `--broadcast`; passed via stdin to `initiad`, temp keyring deleted) |
| `INITIA_ADDRESS` | Optional init1 address for account-specific claim preflight |
| `INITIAD_BIN` | Path to Initia CLI, default `initiad` (must be installed by user) |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `--broadcast` |
| `X_SHARES_RAW` | Shares to unstake; default `780975931` (~$500 LP cost) |
| `STAKE_LP_RAW` | Raw LP to stake; default `1478934058` |
| `GAS_PRICES` | `initiad` gas price, default `0.15uinit` |

## Exact commands

```bash
cd execution-campaign/reports/EX-356-cabal-stale-unbonding-cache/broadcast

# 1) DRY-RUN (default; read-only REST preflight; currently exits 2 with stale-chain blocker)
./run.sh --dry-run
# same: ./submit.sh --dry-run

# Offline message builder (no RPC needed for construction; still preflights first):
./run.sh --build-only

# 2) Broadcast ONLY if L1 is live again, cache is still stale O, and a 25-day no-refresh
#    window is judged realistic; then:
export CONFIRM_BROADCAST=YES
export INITIA_MNEMONIC="<fresh attacker mnemonic in env only>"
./run.sh --broadcast --stage setup    # stake_asset -> initiate_unstake -> batch_undelegate_pending_lps
# wait >25 days (release_time = setup_block_time + 2,160,000 s), no LP cache refresh allowed
./run.sh --broadcast --stage claim    # direct MsgExecute cabal::claim_unbonded_assets_internal [0]
```

`initia_claim.py` preflight checks: latest block freshness ≤300 s (fails → `BLOCKED`), `cabal` module sha256 equals `36379fa2…`, `claim_unbonded_assets_internal` ABI private+entry, `emergency.paused == false`, `get_real_total_unbonding(LP) == 4,957,707,895,735`, `unstaked_release_amount[1] == 2,723,835,118,736`, batch cooldown elapsed. Any mismatch aborts. Broadcast requires `CONFIRM_BROADCAST=YES`, fresh chain, `INITIA_MNEMONIC` env, and `initiad` installed; keys are piped via stdin into a temporary test keyring that is deleted, never printed. `--build-only` prints the exact MsgExecute JSON (also in `unsigned_txs.json`).

## Preflight / abort conditions

1. Latest block age > 300 s → abort (currently ~56,000 s stale).
2. `cabal` module sha256 changed or `claim_unbonded_assets_internal` no longer `is_entry:true`/`private` → abort.
3. `emergency::paused` true → abort (`assert_no_paused` reverts).
4. `get_real_total_unbonding(LP)` != `4,957,707,895,735` (cache was refreshed) → abort; double count gone.
5. `unstaked_release_amount[1]` changed from `2,723,835,118,736` → abort/re-evaluate economics.
6. On claim stage, attacker `CabalStore` entry must exist and `block_time > release_time`; otherwise abort.
7. Batch cooldown: `block_time > last_undelegate_time + 259,200`; currently last_undelegate_time = 1,797,225,006 (2026-12-14), so passed.

## Cross-chain funding and repatriation (UNVERIFIED / NOT AVAILABLE while L1 halted)

- **ETH treasury -> Initia L1**: documented route is Initia Bridge aggregating Skip Go routes: Ethereum USDC -> Circle CCTP / IBC via Noble or Injective -> Initia L1, or LayerZero ETH -> Initia; DEX swap to USDC/INIT. However, the L1 stopped 2026-12-16, the Noble USDC route was closed 2026-11-26, and the bridge/frontends cannot settle while L1 is halted. No live quote is obtainable; route status **UNVERIFIED/UNAVAILABLE**. Fallback: none until L1 resumes; CEX INIT deposits likely suspended during sunset.
- **Initia L1 -> ETH**: reverse route INIT/USDC -> bridge to Ethereum/Injective/Noble -> ETH; also unavailable while L1 is halted. Additionally, the 2026-12-29 sunset proposal says L1 staking/governance ends and migration snapshots are at 2026-12-16 block 24,692,814, so post-snapshot exploit proceeds would not be included in the proposed Ethereum migration claims. Gas token INIT is equally unacquirable now.
- **Profit asset**: LP tokens / USDC-INIT DEX position; realizable USD relies on LP redemption at $0.338081334 / 1e6 raw LP and DEX exit, itself unavailable while L1 is halted.
- **Conclusion**: even ignoring the cache race, ETH funding and repatriation are unavailable now; a NO-GO on operational and timing grounds as well.

## Private mempool / ordering (non-EVM)

- Initia L1 is a Cosmos SDK/Move L1; **no public EVM-style private mempool/MEV relay is documented**. Transactions go to validators through the RPC; ordering is proposer-driven. Mitigation if L1 ever resumes: use your own full node / direct validator RPC, submit close to block time, batch the three setup messages into one tx if possible (MsgExecute vector supported via a single tx with multiple messages), and do not announce the claim. A copycat sees the 25-day pending entry only if it monitors your address; they cannot steal your `CabalStore` entry (signer-scoped) but can destroy the stale-cache edge by calling the public wrapper/`update_all_unbonding_delegation_cache(LP_META)` first. Because that is permissionless and cheap, front-running/refresh risk is H for the edge.
- Batching: `stake_asset` -> `initiate_unstake` cannot be atomic with `batch_undelegate` if the stake share mint is queued via `cosmos::move_execute` and requires next-block processing; plan separate blocks and verify share balance before unstaking.

## Rollback / exit plan

- Setup stage partial failure: if `stake_asset` lands but `initiate_unstake` fails, attacker holds cbl-LP shares; retry `initiate_unstake` with exact share balance before any wait. If `initiate_unstake` lands, entry index 0 exists; `batch_undelegate_pending_lps` is permissionless and can be called by anyone once cooldown passes; if it fails, retry after cooldown.
- During the 25-day wait: monitor `get_real_total_unbonding(LP)`; if it changes from `4,957,707,895,735`, the edge is gone—do not expect profit; claim still returns pro-rata without double count (loss of most LP cost relative to stale-cache expectation). No way to cancel unbonding early.
- Claim stage: direct private entry requires index 0; if multiple entries exist, find the correct index from `cabal::get_unbonding_list(attacker)`; wrong vector aborts. If `claim_unbonded_assets_internal` reverts due `emergency paused` or release_time, wait/abort.
- Because current verdict is NO-GO, do not fund/sign/broadcast. Nothing is broadcast by this package.
