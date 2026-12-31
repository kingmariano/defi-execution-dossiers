# EX-356 — Cabal stale UnbondingDelegationCache double-count — Initia

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-29T14:14:31Z / Initia L1 block 24693849 (checked 2026-12-30T05:5xZ; chain halted)
**Dossier:** `extractables/conditional/EX-356-cabal-stale-unbonding-cache.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`cabal::claim_unbonded_assets_internal` is a `private` `entry` function that skips the cache refresh done by the public wrapper `claim_unbonded_assets`, then computes payout using `assets_store LP balance + stale UnbondingDelegationCache`. At pinned block 24,693,849 the stale cache still holds **O = 4,957,707,895,735 raw LP** (old entries already completed 2026-12-20/23/29) and `unstaked_release_amount[1] = 2,723,835,118,736` shares. The code path is real, but **NO-GO** now: Initia L1 is halted at 2026-12-29T14:14:31Z (>15.6 h stale, after a 13-day halt), the 2026-12-29 Foundation sunset proposal would migrate only the 2026-12-16 block 24,692,814 snapshot to Ethereum, and a fresh attacker needs a 25-day unbond/release lock while any single public LP claim or permissionless cache refresh during those 25 days removes O and destroys the edge. The dossier's $1.43M max profit used an impossible cache state (cache containing O *and* the attacker's own entry) and stale LP price; the live-achievable no-refresh max is ~$804,971 on $1,743,866 capital, the refreshed-cache max is ~$801 on $1,743,866 (uneconomic), and the $500 small-cap path (~$461 gross; min ~$5.42 for $5+) is blocked by liveness/cache-race and unavailable cross-chain funding. Expected net now is **$0**; min capital irrelevant while halted.

## 1. Dossier re-derivation against live state

- Initia L1 `interwoven-1`, latest block **24,693,849** at **2026-12-29T14:14:31.608612604Z**, hash `QwbOVtIcO+KRMgO4UajA5wzC0mZfyP6dps8dHxpV4Qo=` / `0x4306ce56d21c3be2913203b851a8c0e70cc2d2665fc8fe9da6cf1d1f1a55e10a` (fresh `evidence/initia_state.json`, `initia_latest_block_raw.json`, `chain_liveness.json`). Block age at check >56,000 s; latest block tx is a decode-failed empty tx code 18; `rpc.initia.xyz` reports `catching_up=true`. The L1 halted 2026-12-16 at 24,692,814, produced 1,034 empty/decode-failed blocks on 2026-12-29 12:58–14:14 UTC, then stopped again.
- Dossier pin was also 24,692,814 (before the brief empty restart); all 16 Cabal module sha256s freshly recomputed from REST `raw_bytes` are **identical** to dossier (`cabal` `36379fa2…`, `pool_router` `a2e3d559…`, etc.). Fresh ABI: `claim_unbonded_assets_internal` = `visibility:"private", is_entry:true, params:["&signer","vector<u64>"]`; public wrapper `claim_unbonded_assets` queues `update_all_unbonding_delegation_cache(metadata)` before `cosmos::move_execute(...claim_unbonded_assets_internal...)`. Its decompiled body (from dossier `work/cabal/decompiled/cabal.mv.move` lines 480–546) removes the selected `UnbondingEntry`, checks `now > release_time`, and for non-xINIT metadata calls `pool_router::withdraw_assets(metadata)` then `total = assets_store_balance + pool_router::get_real_total_unbonding(metadata)`, `payout = truncate(entry.amount / unstaked_release_amount * total)`, decrements `unstaked_release_amount`, transfers payout. `emergency.paused()` = **false**, no role check on the internal function.
- Live state at block 24,693,849 (`evidence/initia_state.json`):
  - `get_real_total_unbonding(LP)` = **4,957,707,895,735** raw LP (matches dossier; cache not refreshed); entries: 4,836,582,102,014 (completed 2026-12-20), 121,109,619,971 (Dec 23), 37 (Dec 29 04:50), 37 (2027-01-01), 16,173,676 (2027-01-04).
  - `unstaked_release_amount[1]` = **2,723,835,118,736** raw shares; `unstaked_pending_amounts[1]` = 1,000,010; `last_undelegate_time` = 1,797,225,006 (2026-12-14, cooldown passed); `unbond_period[1]` = 2,160,000 s (25 days); Cosmos staking `unbonding_time` = 1,814,400 s (21 days).
  - `assets_store` LP balance = **4,704,556,402** raw LP; `get_real_total_stakes(LP)` = 15,330,068,789 raw LP; cbl supply = 8,094,299,897; `shares_per_lp = 0.5280667698509438`; LP price = **$0.3380813340536681 per 1e6 raw LP** (dossier $0.288066); `get_cabal_tvl` = $1,516,060.12 (dossier $1,245,527.18); DEX USDC-INIT pool = 712,090.081866 USDC / 16,942.532373 INIT / 12,351,215.396592 LP supply.
  - `emergency.paused` = false. Manager `0xdfab…` still has matured CabalStore entries (pool-1 entry 1,000,000 raw shares release_time 1,769,436,000); only that signer can claim them.
- Difference table:

| Item | Dossier (block 24,692,814 / 2026-12-16T12:56:45Z) | Live (block 24,693,849 / 2026-12-29T14:14:31Z) | Difference |
|---|---:|---:|---|
| code hashes / ABI private entry | unchanged | identical | none |
| chain state | halted, 3 providers frozen | halted again after 1,034 empty blocks 2026-12-29 | now 15.6 h stale; resumed briefly then stopped |
| raw state (cache / release / assets LP / supply / pending) | 4,957,707,895,735 / 2,723,835,118,736 / 4,704,556,402 / 8,094,299,897 / 1,000,010 | identical | none; timestamp advanced to Dec 29 so old entries definitely completed |
| LP price / TVL | $0.288066 / $1,245,527.18 | $0.338081334 / $1,516,060.12 | oracle price moves +17.4% / +21.7% |
| max profit / capital | $1,428,825.76 / $1,485,881.94 at old price | $804,970.64 / $1,743,866.24 live-achievable (no refresh); dossier $1,676,903.76 at fresh price requires impossible cache containing own entry | dossier max state impossible; stale LP price |
| small capital path | not evaluated; "capital gate ~$1.49M" | $500 LP → ~$461 gross; min $5.42 LP for ≥$5 gross (if cache never refreshed 25d) | dossier missed sub-$500 sizing though path is blocked |
| governance | not known | 2026-12-29 sunset/migration proposal; snapshot 24,692,814 | new decisive blocker |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Initia L1**: documented route is Initia Bridge (Skip Go aggregation: Ethereum USDC → CCTP/IBC via Noble or Injective → Initia L1; or LayerZero ETH → Initia; then Initia DEX swap to USDC-INIT LP). At check the L1 is halted, the Noble USDC route was closed 2026-11-26 per ecosystem profile, and no live quote/settlement is available; route status **UNVERIFIED/UNAVAILABLE**. Fallback: none while halted (CEX INIT deposits likely suspended during sunset).
- **Initia L1 -> ETH**: reverse INIT/USDC → bridge/cross-chain to Ethereum/Injective/Noble → ETH; unavailable while halted. Also, the 2026-12-29 sunset proposal sets the L1 snapshot at block 24,692,814 (2026-12-16), before any fresh attacker position; post-snapshot exploit proceeds would not be in proposed Ethereum migration claims.
- **Gas token**: INIT; unacquirable while halted; negligible amount needed per tx but no live funding.
- **Profit asset**: LP tokens / USDC-INIT position; realizable USD at $0.338081/raw LP requires DEX liquidity removal on a live L1; not available now. Net repatriated value now: **$0**.

## 3. Private mempool / front-running

- Initia L1 is a Cosmos SDK/Move L1; **no public EVM-style private mempool/MEV relay is documented** for transaction ordering. Mitigation if L1 ever resumes: use own full node/validator RPC, submit near block time, batch setup messages into one tx where possible, do not announce the pending entry.
- Copycat/refresh analysis: the attacker's `CabalStore` entry is signer-scoped and cannot be stolen; however, the stale-cache edge is globally destroyable. Any holder's public `claim_unbonded_assets` or anyone's permissionless `pool_router::update_all_unbonding_delegation_cache(LP_META)` in the 25-day wait refreshes the cache and drops completed O. The cache reads 4.957M LP / ~$1.68M at fresh price; existing release-share holders are strongly incentivized to claim as soon as L1 runs. Risk of losing the edge is H; worst-case loss of attacking is the LP cost (up to $500 small path or $1.744M max path) minus fair payout, plus gas/bridge.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (USDC-INIT LP)**: **impossible by construction** — the path requires `UnbondingEntry.release_time > block_time + 2,160,000 s` (25 days) and Cosmos `unbonding_time = 1,814,400 s` (21 days). No flashloan can span 25 days/repay in the same transaction regardless of lender. Also no verified atomic LP flash lender was identified on Initia; Aave V3/Morpho/Euler aren't assumed, and no live fork test is possible while halted.
2. **Acquisition-only flashloan**: **impossible** — must acquire LP (`stake_asset`), mint cbl LP, burn on `initiate_unstake`, then wait >25 days for the LP to return from staking; cannot repay same-tx. Best non-atomic funding is wallet capital (~$5.42 min for $5 gross; $500 path yields ~$461 gross) plus bridge/gas, not a flashloan.
3. **LP/receipt/PT token flashloan**: the receipt token is `cbl-USDC-INIT` (`0xa335…`), but holding the receipt does not bypass the unbonding release time; redeeming/transferring receipt does not create a matured entry. No verified lending market for cbl LP; atomic flashloan still impossible due 25-day lock.
4. **Flashloan + collateralized loop**: no verified lender for cbl LP or USDC-INIT LP on Initia; and any loop would still have to hold the entry across 25 days. Net math if one existed: with stale O, $500 capital yields ~$461 gross; max X=R yields $804,971 on $1.744M; but a flashloan must be repaid immediately, so not applicable.
5. **Cross-chain / non-atomic variant**: the only variant is non-atomic wallet-funded staking + 25-day lock. It requires cross-chain ETH funding and repatriation (both unavailable while L1 halted) and surviving 25 days with zero cache refreshes; we label funding route UNVERIFIED/unavailable.
6. **Final determination**: **impossible atomically (25-day release_time + 21-day Cosmos unbonding); best non-atomic = wallet-funded 25-day lock with $5.42 minimum LP ($500 path ~$461 gross), but blocked by L1 halt/sunset and cache-refresh race.** `flashloan_feasible=false`, provider none, fee $0.

## 5. Minimum capital and loopability

- If L1 resumed and cache stayed stale 25 days: minimum for ≥$5 gross profit is `X=8,459,450` shares / `p3=16,019,659` raw LP = **$5.42** LP capital (plus gas + cross-chain funding costs, UNVERIFIED/unavailable) locked 25 days. At the $500 LP budget: `p3=1,478,934,058` raw LP, `X=780,975,931` shares → gross profit **$461.47** (ROI ~92% per 25 days) but total-loss risk if cache refreshed. Max path cost $1,743,866.24, no-refresh profit $804,970.64.
- Current reality: chain halted, no bridge funding; all-in min capital cannot be deployed, so effective min capital now is undefined/unavailable. Dossier's "capital gate ~$1.49M" is wrong for small sizes (it addressed only max extraction); but since the only path >24h and cache-race dependent, no executable GO.
- Loopability: **not loopable** (`loopable=false`, `loops=0`). Each attacker can create at most own entry; repeated loops would need repeated 25-day unbonds and depend on stale cache surviving; no epoch/reward stream. Binding constraint: chain liveness + 25-day lock + no cache refresh; stop condition: cache value changes from 4,957,707,895,735 or L1 halts.

## 6. Maximum profit and siblings

- Live-achievable maximum **if** stale O persists and L1 operates 25 days: X=R gives **$804,970.64** profit on **$1,743,866.24** LP cost (payout 7,539,123,347,618 raw LP; 2,380,997,000,254 raw LP profit). Dossier max $1,428,825.76 assumed (a) old LP price $0.288066 and (b) cache containing O plus attacker's own entry; at fresh price that impossible state would be $1,676,903.76. With cache refreshed (own entry only) max is **$800.73** on $1,743,866 (uneconomic).
- Sibling table:

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Cabal pool 1 LP stale-cache path | Initia | package `0x53c3…`, StakePool `0xe214…` | 4.957M stale LP (~$1.676M) + assets_store 4,704 LP; DEX LP supply 12.35M | max $804,971 (no refresh, 25d, halted) | code present, cache stale, L1 halted — evidence `initia_state.json` |
| Cabal pool 0 xINIT entries | Initia | same package/assets_store | xINIT 5.69M units | $0 from this bug | internal function pays `entry.amount` exactly for xINIT metadata (no double count) |
| Cabal-1 EVM vaults | Cabal L2 | historical `0x5Eb1…` / `0x69fdf…` | historical DefiLlama $122,557 (2026-12-16) | unverified | L2 halted; all endpoints 503; excluded |
| Strat-1 MiniMove vault | Strat L2 | historical modules `0x9a83…` / `0xd49d…` | historical $503,389 (2026-11-09) | unverified | L2 halted; RPC 503; excluded |
| Other Initia pools/markets with same cache | Initia | only pool 1 LP cache path found | — | 0 | `get_real_total_unbonding` only double-counts non-xINIT; no second LP pool in ModuleStore |
| Dossier overlap | — | — | — | — | `pocs/INDEX.csv` 416 rows: only EX-356 mentions Cabal; no prior EX report touches `0x53c3…`; no duplicate |

- What caps max: cache remaining stale + no third-party refresh + L1 liveness; liquidity of USDC-INIT DEX pool (LP supply 12.35M; max path needs 5.16M LP = 42% of LP supply via single-sided/proportional mint, with price impact) and exit liquidity.

## 7. Timing, locks and maturity

- Gates: (1) L1 block production (currently halted; latest block 2026-12-29T14:14:31Z; 0 blocks for >15.6 h); (2) attacker `initiate_unstake` release_time = block_time + 2,160,000 s (25 days; Cosmos unbonding 21 days); (3) no LP cache refresh/public claim for the entire window; (4) batch cooldown `block_time > last_undelegate_time + 259200` — already passed since 2026-12-14. Gate cannot be manufactured: release_time fixed by module; cache stale state can only be preserved passively, not forced.
- Locks >24 h: yes, 25 days. If L1 resumed at 2026-12-30T05:15Z, earliest maturity is release_time **1800767700 = 2027-01-24T05:15Z**; actual date = first resumed block + 2,160,000 s. Profit at maturity in that hypothetical = ~$461 gross for $500 path or $804,971 max, **only if** cache still equals O; no way to shorten release time (manager-only `set_unbond_period`, not ours), no secondary market/early exit for cbonb entries.
- Dated calendar (hypothetical only): T_resume +0 setup tx (stake/unstake/batch) → +21d Cosmos unbonding complete → +25d `release_time`; call direct private claim before any LP cache refresh → LP payout → DEX remove liquidity → bridge out; current L1 halted/sunset means calendar cannot start.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Chain liveness: L1 halted / sunset migration | H (current) | H | Monitor block production and governance; abort while stale; no broadcast until live | **H — current decisive blocker** |
| Cache race: any LP claim/wrapper/permissionless refresh during 25d drops O | H | H | Monitor `get_real_total_unbonding(LP)`; abort if changes; no way to prevent others; own entry cannot be inserted with O after completion | H |
| Smart contract: private entry not callable / MoveVM rejects private entry | L | H | Fresh ABI + dossier movevm source confirm is_entry only; not broadcast-verified while halted | M |
| Smart contract: paused/upgrade/COMPATIBLE package change | L | M | Preflight checks module sha256 and pause flag; manager multisig can upgrade | Low |
| Market: LP price/depeg/slippage on ~$1.74M or $500 DEX acquisition/exit | M | H | Size down to ≤$500; exact DEX reserves recorded; DEX liquidity remove unverified while halted | H for max path; M small |
| Execution: no ETH<->Initia funding route; gas token unavailable | H (current) | H | None while halted; wait for bridge/migration; UNVERIFIED quote | H |
| Counterparty/admin: existing holder claims first, manager pause/upgrade | H | H | Monitor; no control; manager has matured entries alert | H |
| Regulatory/legal: sunset claim eligibility / sanctions / migration KYC | M | M | Proposed snapshot excludes post-snapshot positions; legal review | M |
| MEV/ordering: validator sees pending entry and/or refreshes cache | M | H | Own node, timely submit; cannot hide 25-day entry | M-H |
| Token behaviour: cbl share rounding/decimal edge | L | L | 6 decimals; model exact truncation; min capital small | Low |

- Worst-case loss: if attacker commits the $500 small path and cache is refreshed, expected LP returned is tiny (~fair pro-rata share) vs 1.48M raw LP spent (~$500), so worst-case loss ~$500 + gas + bridge fees (all-in > $500 if funded); max path worst-case >$1.74M loss. Current no-broadcast outcome loss $0.

## 9. Execution package

- Files: `broadcast/initia_claim.py` (chain-native preflight + guarded broadcaster reading `INITIA_MNEMONIC` from env only; never prints/writes keys; default `--dry-run`; `--build-only` prints exact MsgExecute JSON; `--broadcast` requires `CONFIRM_BROADCAST=YES` and live preflight), `broadcast/submit.sh`/`run.sh` (dry-run default, exits 2 on blockers), `broadcast/unsigned_txs.json` (exact 4-step MsgExecute JSON at pin with base64 BCS args for X=780,975,931 / p3=1,478,934,058, plus max-path parameters), `broadcast/README.md`.
- Exact commands: `cd broadcast; ./run.sh --dry-run` (currently exits 2: “Initia L1 stale/halted: latest block 24693849 … 56339s old”); `./run.sh --build-only`; broadcast only if L1 resumes and cache remains stale: `CONFIRM_BROADCAST=YES INITIA_MNEMONIC=<env> ./run.sh --broadcast --stage setup`, wait >25d with no cache refresh, then `--stage claim`.
- Preflight/abort: block age ≤300s, `cabal` module sha256 unchanged, private+entry ABI confirmed, `paused==false`, `get_real_total_unbonding(LP)==4,957,707,895,735`, `unstaked_release_amount[1]==2,723,835,118,736`, cooldown passed, claim-stage entry release_time passed.
- Simulation/evidence: `evidence/initia_claim_dryrun.log` (read-only blocked run); `evidence/initia_state.json`; `evidence/exploit_model_fresh.json`. No transaction was signed/broadcast.
- Private-mempool: non-EVM, none documented; use own node/direct validator RPC, batch, timing.
- Rollback: setup partial: retry stake/unstake before cooldown; if entry created, `batch_undelegate_pending_lps` permissionless; during 25d monitor cache, no early cancel; claim wrong index reverts; because NO-GO, do not fund or broadcast.

## 10. Verdict and reasoning

**NO-GO (`no_go`), confidence MEDIUM.** Decisive verified blockers: (1) Initia L1 halted at block 24,693,849 / 2026-12-29T14:14:31Z, >15.6 h stale at check, after a 13-day halt and a brief 1,034-block empty restart; no tx can be included and a 25-day lock cannot mature; (2) Initia Foundation 2026-12-29 sunset/migration proposal sets the L1 snapshot at 24,692,814 (2026-12-16) before any new attacker position and says L1 + six rollups remain halted; (3) stale-cache edge requires zero LP cache refreshes/claims for 25 days while existing holders of 2.7238M release shares (~$1.68M) have matured claims and any public claim/permissionless update removes O; (4) the dossier's max profit state (cache includes old O and attacker's own p3) is impossible now because O entries completed before the current block time; live no-refresh max is $804,971 on $1.744M, refreshed-cache max $801 on $1.744M; (5) cross-chain ETH funding/repatriation to Initia is unavailable/unverified while halted. What would change the verdict: L1 officially resumes and stays live >25 days, bridge funding is live with verified quote, and there is credible evidence no LP cache refresh occurs for the window (or a holder provides a pre-existing matured entry—not available to us); then minimum ~$5.42 LP plus costs could mature ~2027-01-24 (if resumed 2026-12-30T05:15Z) as `maturity_gated`. Until then expected net now = **$0**, max realizable now = **$0**.

## 11. Evidence index

- `evidence/initia_state.json` — fresh block header/hash/time, 16 module sha256s + ABI of private entry, resources (ModuleStore, PoolRouter, StakePool, UnbondingDelegationCache, pause, manager CabalStore), views (cache, stakes, supply, pending, price, balance, TVL), DEX pool info, staking params, latest tx responses.
- `evidence/initia_latest_block_raw.json` — raw latest block response.
- `evidence/chain_liveness.json` — sampled block heights/times, block-age 56,011+ s, empty tx code 18, restart then halt, halt/sunset context.
- `evidence/initia_sunset_forum_post.json` — Foundation sunset/migration post text/raw (2026-12-29T14:09:51.486Z).
- `evidence/exploit_model_fresh.json` — exact live arithmetic for no-refresh, impossible dossier state, refreshed-cache path, min $5 path, $500 path.
- `evidence/calculations.md` — formulas, state, dossier reconciliation.
- `evidence/initia_claim_dryrun.log` — `./run.sh --dry-run` blocked output (exit 2).
- `evidence/unverified.md` — L1 liveness, bridge/repatriation, MoveVM private-entry broadcast, L2s, stake-view residual.
