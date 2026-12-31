# EX-70 — Rain `closePool(uint256)` missing winner validation / early close — Arbitrum One

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH (live bug, deployed code, bond math, owner-voter dependency, and fork dispute loss verified) · **State checked at:** 2026-12-22T01:11:19Z / pinned block `535522070` (Arbitrum One ts `1797901879`)
**Dossier:** `extractables/conditional/EX-70-rain-close-pool-validation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is **live and unchanged** at pin `535522070`: 53 non-AI pools use `ResolutionFacet.closePool(uint256)` with only `block.timestamp <= startTime` and **no `1..numberOfOptions` winner bound**; fork `closePool(999)` succeeds and `claim()` pays the 0.3% resolver+closing fee after 2 h. 53/53 vulnerable pools' balances reproduce the dossier aggregate exactly (ended USDT `1,117,839,998` raw; ended RAIN `4,957,585.895925878418338602` RAIN; 100 raw dust).
- **Decisive blocker — victim-inaction dependency with real bond loss:** **all 53/53 pools have the pool owner as an existing voter** (`userVotes(option, owner) > 0`). Within the 2-hour `DISPUTE_WINDOW`, any voter can call `openDispute()`; fork proof (`RainDispute.t.sol`): attacker PnL after owner dispute is **`-10 USDT`** (0x729b), **`-56,202.077502644738819929 RAIN` (~`-$93.4`)** on the big RAIN pool, and **`-13 USDT`** on the live pool. The disputer's fee is refunded when the valid winner replaces the invalid 999. No permissionless way exists to prevent or shorten this 2 h window (`tooEarly()` is resolver-only).
- **Dossier errors:** (a) it assumes a **10 USDT bond each**; live measured bonds are 10 USDT (v1 current USDT), 20 USDT (v1 earlier), **100 USDT** (v2 earlier/v2 earlier2 USDT), 5,973.86 RAIN (v1 current/v2 earlier RAIN), and **56,202.0775 RAIN (~$93.4)** (v2 earlier2 RAIN). Total parallel bond need for the 52 ended pools is **3,790 USDT + 186,527.81 RAIN ≈ $4,100**, not ~$520. (b) It says 2,592 RAIN ≈ "$4.3k"; at live RAIN `$0.0016619`, 2,592.445 RAIN = **`$4.31`**, not `$4.3k` (1000× arithmetic error). (c) It did not fork-test RAIN-base pools; we did and confirmed claim works but bond is `56,202.0775 RAIN`, and found v1-earlier `0x64c78a` pays **0 fee** to proposer.
- **Best single target < $5:** live pool early-close net `4.458062 USDT`; big RAIN pool net after bond buy/sell round-trip `2.675608 USDT`; 0x729b ended USDT `1.192948 USDT`. Combining the optimal 10-pool under-$500 set gives **best-case no-dispute net `$8.18`** after gas/DEX/bridge (min capital `~$277.82`), but **any single dispute wipes multiple times the profit**; at illustrative 5% per-pool dispute probability selected-set EV is **~`-$5`**, at 10% **~`-$19`**.
- **NO-GO — `no_go`.** Requires every one of 10 owners (and 53/53 across the full set) to stay silent for 2 h; the campaign NO-GO rule "requires a victim who will not act" applies. What would flip: a pool with zero voting participants (none at pin), or bond loss capped/made impossible while dispute removed, or owners provably inactive/renounced with no voter path, or legal/operational acceptance of griefing 95% user funds. Complete guarded broadcast package still provided.

## 1. Dossier re-derivation against live state

- **Chain / pins:** Arbitrum One chainId `42161`. Dossier pin `535479595` (ts `1797889263`, 2026-12-21 21:41:03Z) → live pin **`535522070`** (ts `1797901879`, 2026-12-22 01:11:19Z), hash `0xd17f2c421c342ba9d8a2794406ecc8efa132796ca1509b6b4dfe1ad6e5fc82d5`; delta `+42,475` blocks / `12,616 s` (`3.50 h`). Read-only RPC `https://arbitrum.gateway.tenderly.co` and `https://arb1.arbitrum.io/rpc`; raw reads in `evidence/live_state_pin.json`.
- **Enumeration live:** factories v1 `0xccCB3C03D9355B01883779EF15C1Be09cf3623F1` (`totalPools=2,471`) and v2 `0xA8640B62D755e42C9ed6A86d0fc65CE09e31F264` (`totalPools=381`) = **2,852 pools**; 219 unfinalized; **53 vulnerable non-AI `closePool(uint256)` pools** (1 live + 52 ended), identical counts/aggregates to dossier.
- **Deployed code hashes unchanged (live at pin):** v1 current ResolutionFacet `0x11525B5a7029c31663d0F730dd4e0feC7eA9a62c` 8,030 B hash `0x3606b7c9…4185c1`; v2 current `0x50B53163686f760427BE67b212003dCC023f6b3C` 9,042 B hash `0x5c0ba221…a5ac33`; v2 earlier `0x61b09c9ea08575f91fff6de32bf3579dff05d572` / `0x17182c0b525bc94d45f8d1a8f425ae2cf45a90f9` 8,065 B hash `0x16db2334…85bef`; v1 earlier `0xfcc85893f66adf3657b7ffdd6ce034bb6cf23763` 8,439 B hash `0xc583c6d1…061898`. Claim facets v1 `0x9603…73dC` hash `0xe13ac5…91e6f`, v2 `0xabF0…9d11` hash `0x9f4a46…814cc7`; dispute facet `0xda29a919…5399` hash `0xa4f738…408977`. All source-verified (Etherscan V2).
- **Bug path in deployed code:** `ResolutionFacet.closePool(uint256 proposedWinner)` checks only `block.timestamp <= ds.startTime`, `!poolFinalized`, `!resolverIsAI`; sets `ds.winner = ds.proposedWinner = proposedWinner` with **no `1..numberOfOptions` check** (same facet's `chooseWinner` validates `option > 0 && option <= numberOfOptions`). `_calculateAndEscrowBond()` pulls `clamp(allFunds/1000, RESOLUTION_FEE_MIN/MAX via oracle quotes)` in baseToken; `_calculatePoolFees()` sets 0.3% (resolver 1 + closing 2 per 1000) plus 95% winningPoolShare. `ClaimFacet.claim()` after `endTime + 7200` refunds bond only when `proposedWinner == winner` and pays `resolverShare + closingShare` to `resolutionProposer` even when `totalVotes[invalidWinner]==0`; ordinary voters revert `IneligibleToClaim` and 95% `winningPoolShare` is frozen. For non-AI pools, `block.timestamp` is after `startTime` for both live (start 1774559792, end 1863561600) and all ended pools; `closePool(999)` is permissionless now.
- **Live raw state (key pools):** live `0x0000ee…86f6f`: `allFunds=10,000,000` (10 USDT), `USDT balance=11,000,000`, `numberOfOptions=3`, `poolFinalized=false`, `resolverIsAI=false`, `endTime=1863561600`, owner/resolver as dossier, option votes/totalFunds `10M/10M/10M` and `5/4/1 USDT`; `0x729b…d2c7`: `allFunds=397,649,998`, `balance=398,649,998`, `opts=4`, unfinalized; big RAIN `0x373294…df66`: `allFunds=864,148,406,404,629,585,000,000`, `balance=4,628,205.578455616557444546 RAIN`, `opts=3`, unfinalized; `0xa6fd82…a5a6`: `allFunds=181,592.382047595873884582 RAIN`, balance `321,137.629306… RAIN`.
- **Fork proofs at pin (`evidence/fork_test.log`):**
  - Single invalid winner 0x729b: bond `10,000,000` raw (10 USDT), `winningPoolShare=377,767,503`, claim profit **`1,192,948` raw = 1.192948 USDT**.
  - Live pool early close (`enterOption(3,3e6)` then `closePool(3)`): bond `10,000,000`, after `allFunds=13,000,000`, profit **`4,458,062` raw = 4.458062 USDT** (dossier exact).
  - Big RAIN pool `closePool(999)`: bond **`56,202,077,502,644,738,819,929` wei = 56,202.077502644738819929 RAIN** (~$93.4), `winningPoolShare=820,940.986… RAIN`, profit **`2,592.445219213888755 RAIN`** (`$4.31` gross at live RAIN; after bond DEX roundtrip `2.6756 USDT`). RAIN2 `0xa6fd` profit `544.777146142787621653 RAIN` with same `56,202.0775 RAIN` bond.
  - Dispute negative controls (`RainDispute.t.sol`): owner `openDispute()` + resolver `chooseWinner(1)` → attacker PnL **`-10 USDT`** (0x729b), **`-56,202.0775 RAIN`** (big RAIN), **`-13 USDT`** (live); all 3 PASS.
  - Claim before window reverts; double `closePool` reverts.
  - Per-pool measurement (`RainPerPool.t.sol`): v1 earlier `0x64c78a` delta = bond only (`20,000,000` raw; 0 fee), so excluded from optimal set.
- **Difference table (dossier vs live):**

| Item | Dossier claim | Live observation at pin 535522070 | Difference / correction |
|---|---|---|---|
| Vulnerable non-AI pools | 1 live + 52 ended | 53 total (1 live + 52 ended), exact aggregate match | none |
| Facet code hashes | listed 5 facets | all 5 hashes match live | none |
| Live pool / 0x729b profit | 4.458062 / 1.192948 USDT | fork reproduces exact | none |
| Bond rule | "10 USDT bond each" (~$520 total) | 10 USDT v1 current (7 ended + live); 100 USDT v2 USDT (36+1); 20 USDT v1 earlier; 5,973.86 RAIN v1 RAIN; **56,202.0775 RAIN** v2 earlier2 RAIN; all-52 parallel **3,790 USDT + 186,527.81 RAIN ≈ $4,100** | **dossier wrong**; >$500, not ~$520 |
| RAIN pool value | "2,592 RAIN (~$4.3k at implied ~$0.00165/RAIN)" | 2,592.445 RAIN × $0.0016619 = **$4.31** | **1000× arithmetic error in dossier** |
| Dossier RAIN pools claim | aggregate estimate only; no RAIN-base fork test | RAIN-base `claim()` works on fork; bond 56,202 RAIN; pool after shows 95% stranded | new verified path |
| v1 earlier 0x64c78a | counted as 0.3% fee pool | fork delta = bond only → **0 fee** to proposer | dossier overcounted this pool |
| Dispute condition | "any pool participant can dispute... confidence MEDIUM" | **53/53 owners are voters**; owner is participant in all pools; fork dispute causes bond loss 10/100 USDT or 56k RAIN | stronger decisive blocker (victim inaction) |
| 2h wait | noted DISPUTE_WINDOW | `DISPUTE_WINDOW=7200`; claim requires `> endTime+7200`; maturity 0.0833 d | verified |

- **Still reachable / no upgrade/pause:** all 53 pools unfinalized; no lock/guard beyond 2 h dispute; `closePool(999)` succeeds on fork. Owner/resolver can call `tooEarly()` only after attacker's close, not before; no admin pause in these facets.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Treasury chain:** Ethereum mainnet → target **Arbitrum One** (chainId `42161`); native gas token is ETH (no separate gas-token acquisition). For the selected 10-pool best-case set capital is ~$278, funded with `0.20 ETH` (`$295.57`).
- **ETH → Arbitrum (funding):**
  1. **Primary fast route — Relay intents (live quote `evidence/bridge_quotes.json`):** `0.20 ETH` → **`0.199885891733153531 ETH`** on Arbitrum; relayer fee `0.000114108266846469 ETH` (`$0.169`), source gas `0.000004081380436096 ETH` (`$0.006`); ETA ~1 min (`timeEstimate: 1`). Minimum not probed (`UNVERIFIED` exact min; 0.20 comfortably accepted).
  2. **Official Arbitrum bridge fallback:** L1 gateway router `0x4Dbd4fc535AcC7B0b4d6E6eA0a563E2C8cE7f0E9` `depositETH`/retryable ticket; L1 gas only, no protocol bridge fee, ~10–15 min; withdrawal back takes ~7-day challenge period. Also CEX fallback (KYC, withdrawal min/fee/delay; worse).
- **Token acquisition on Arbitrum:**
  - **USDT (6 decimals):** WETH→USDT Uniswap V3 0.05% pool `0x641C00A822e8b671738d32a431a4fb6074e5c79d`; live quote `0.199385891733153531 WETH → 294.789902 USDT`; needed `183 USDT` for bonds/votes + `94.3158 USDT` to buy RAIN bond.
  - **RAIN (18 decimals):** USDT→RAIN Uniswap V3 0.3% pool `0x12A46B5De0C34ade7eEE54a2c3310001b303A20e` (live liquidity ~`$49.6k`, 24h volume ~`$9.2k`, price `$0.001664`; Dexscreener + on-chain quote). Quote: `190 USDT → 112,598.1935 RAIN`; `94 USDT → 56,014.9212`; `94.5 → 56,311.2490` ⇒ exact `56,202.0775 RAIN` bond costs **~94.3158 USDT** (slippage/0.3% fee included). WETH/RAIN 1% pool `0xD130…` also exists but USDT route is better.
- **Arbitrum → Ethereum (repatriation):**
  1. **Primary fast route — Relay intents:** `0.196 ETH` → **`0.195884864540566895 ETH`** on Ethereum; relayer fee `0.000115135459433105 ETH` (`$0.170`), gas `0.000000720806211400 ETH` (`$0.001`); ETA ~3 min (`timeEstimate: 3`). After claims: sell all RAIN (`58,794.5227`) for `96.991408 USDT` on `0x12A46…A20e`; swap total USDT (~304.009) to WETH via `0x641C…c79d` (~0.205358 WETH) and unwrap; combine with leftover ETH after Arbitrum gas (~0.0003 ETH) ≈ `0.20566 ETH`; bridge back ~`0.20554 ETH`.
  2. **Fallback official Arbitrum withdrawal:** L2→L1 Outbox/Root after ~7-day challenge (L1 prove/finalize gas, no fee, >24 h lock). CEX/USDC bridge fallbacks worse by fixed fees.
- **Net repatriated value after all costs (best-case no disputes):** gross fee income `9.217618 USDT` → Arbitrum gas `~0.0001968 ETH` (`$0.291`, 9.77M gas × 0.02008 gwei + L1 data ~`$0.03`) → DEX/price impact `~$0.38` → Relay round-trip fees+source gas `~$0.35` → **net `~$8.18`** (`0.005534 ETH` gain vs 0.20 ETH funding). This is best-case only; any one owner dispute loses 10–100 USDT or `$93.4` of RAIN.

## 3. Private mempool / front-running

- **Arbitrum One:** **no public peer-to-peer mempool**; transactions go to the sequencer's private queue. Since **2026-09-23 Arbitrum One uses Priority Gas Auctions (PGA)** (Timeboost express lane decommissioned); ordering is by priority fee then arrival; there is **no canonical Flashbots-Protect/MEV-Blocker relay on Arbitrum**. Submit via trusted RPC (`https://arb1.arbitrum.io/rpc`, `https://arbitrum.gateway.tenderly.co`), your own node, or direct sequencer endpoint **`https://arb1-sequencer.arbitrum.io/rpc`** (accepts only `eth_sendRawTransaction` / `eth_sendRawTransactionConditional`) with adequate priority fee. Do not use an Ethereum public mempool.
- **Package:** close phase is one `closeInvalid`/`closeLive` batch tx (atomic per function); claim phase is one `claimAll` tx after 2 h. No multi-step partial state except token transfers/deploy before close; use a single transaction per phase and direct sequencer submission.
- **Copycat/front-run analysis:** `closePool(999)` is permissionless and visible once sequenced; a competing bot can close the same pool first and take the 0.3% fee (then you lose the race and gas). `claim` after 2 h can be called by the legitimate `resolutionProposer` (beneficiary only in helper; if another calls claim first, they get their own shares and the proposer still receives resolver/closing fee? `claim` first-claim distributes fees to `resolutionProposer`; only proposer gets fee). Mitigation: direct sequencer path/low latency, preflight fresh block; however MEV is secondary to the owner-voter dispute blocker. No private-mempool provider can prevent post-inclusion `openDispute()`.

## 4. Flashloan feasibility

- **Verdict: not economically viable; `flashloan_feasible=false`, fee `$0` in verdict because no profit to finance (best capital requirement ~$278 fits $500, but flashloan cannot eliminate dispute risk).**
- Hypotheses tested (exact math):
  1. **Atomic flashloan of required asset:** Borrow 183 USDT + 56,202 RAIN bond via Balancer V2/Aave V3 Arbitrum; flashloan provider Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`? (Arbitrum Aave V3 Pool) / Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` for USDT; RAIN has no deep lending market (only DEX liquidity $49.6k), so atomic RAIN flashloan unlikely; even if borrowed, premium 0.05% + DEX round-trip + 2h dispute wait makes atomic repayment impossible: closePool returns nothing until `endTime+7200` > same tx; flashloan cannot span 2 h. So **non-atomic by construction** (must hold bond 2 h) → flashloan cannot fund atomic execution.
  2. **Acquisition-only flashloan:** borrow 183 USDT + 56,202 RAIN, close pools, but cannot claim/repay until 2 h; flashloan reverts; no atomic repayment path. Non-atomic capital must be own/collateralized loan.
  3. **LP/receipt/PT/collateral token flashloan:** none accepted/produced by Rain; pool positions are internal votes/liquidity, not transferable ERC20; N/A.
  4. **Collateralized loop:** no yield/borrow loop; borrowing against ETH to hold 2 h costs interest and does not reduce dispute risk; no loop.
  5. **Non-atomic substitute:** own $278 capital held 2 h; best case $9.22 gross / ~$8.18 net if zero disputes; worst case loss ~$277 (all bonds) / ~$94 (big RAIN bond) — see risk section. Not flashloanable.

## 5. Minimum capital and loopability

- **Selected optimal under-$500 set (10 pools: 9 ended + live):** USDT `183` (7×10 v1 current + 100 v2 USDT + 10 live bond + 3 live votes) + RAIN bond `56,202.0775` (buy cost `94.3158 USDT`) + Arbitrum gas `~$0.32` + funding quote cost `$0.18` = **min all-in `~$277.82`** (`0.188 ETH`-equivalent; ≤ `$500`, headroom `$222`). Flashloan unnecessary for capital, but **capital is not the binding constraint**.
- **If attempting all 53 pools:** bonds `3,790 USDT + 186,527.81 RAIN (~$310) ≈ $4,100` → `>$500` capital-gated, and most v2-earlier USDT pools pay only `$0.03` per `$100` bond (0.03%) with owner-voter dispute risk; RAIN small pools have negative net after bond buy/sell. Not viable.
- **Loopability:** `loopable=true`, selected `loops=10` (one close + one claim per pool/batch; bonds refunded after 2 h, principal recyclable across remaining pools). Profit per pool is one-shot: live `4.458062`, 7 v1 USDT `1.489948` total (per pool 1.192948, 0.15, 0.027, 0.03×4), 0x5969 `0.594`, big RAIN `2.592445 RAIN` (`$2.6756` net after DEX). Cumulative best-case `9.217618 USDT` (`$9.22`); after all costs `$8.18`.
- **Binding constraint / decay / stop:** every pool can only be finalized once; **owner-voter dispute risk** is the binding constraint (not capital or gas). Stop condition: after claim/refund; any `ResolutionProposed` with invalid winner can be disputed for 2 h; no way to shorten. Remaining 43 pools are zero-fee (`0x64c78a`), tiny/negative after bond/DEX (35 v2-earlier USDT + small RAIN pools).

## 6. Maximum profit and siblings

- **Optimized size under `$500`:** select 10 pools as above; gross `9.217618 USDT`; after all-in costs **best-case `~$8.18` only if zero disputes** (detailed arithmetic in `evidence/calculations.json`). **Do not treat this as expected profit:** every target has an existing owner-voter; fork dispute tests show a single dispute turns attacker PnL to `-10`/`-100 USDT` or `-56,202 RAIN`. At 5% per-pool dispute probability expected value ≈ `-$5.1`; at 10% ≈ `-$19.3`. Without live pool, best-case net is `~$3.9 < $5`.
- **Cap by real liquidity / exit:** RAIN exit via Uniswap V3 `0x12A46…A20e` (`$49.6k` liquidity, 24h volume ~$9.2k); selected RAIN size 58,794 tokens (~$98) exits with ~0.3% fee + ~1.3% price impact on bond buy and ~0.3% on sale; larger RAIN pool set price impact wipes profit (`a6fd` bond 56,202 RAIN extra costs > its $0.90 gross). USDT pools exit to USDT directly; USDT can swap to WETH/USDC.
- **Sibling table (all 53 non-AI pools; full table in `evidence/siblings_table.md`):**

| Target / group | Chain | Address | TVL / allFunds | Bond measured | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---:|---|---|
| Live early-close (option 3) | Arbitrum | `0x0000ee6167936E03B58d80D2F4a3A5B6EEC86f6f` | 10 USDT allFunds (11 balance) | 10 USDT + 3 votes | 4.458062 USDT | live bug; **NO-GO dispute** | fork `testLivePoolEarlyClose` |
| Big RAIN ended invalid winner 999 | Arbitrum | `0x373294BC2f56e495714C19C4E94e28dD7b89df66` | 864,148.4064 RAIN allFunds | 56,202.0775 RAIN (~$93.4) | 2,592.4452 RAIN = $4.31 gross / $2.68 net DEX | live bug; **NO-GO dispute** | fork `testRAINPoolInvalidWinner` |
| 0x729b ended USDT | Arbitrum | `0x729bF9bcf0ef11dF5C33a3597A58BCDc270bD2C7` | 397.649998 USDT | 10 USDT | 1.192948 USDT | live bug; NO-GO dispute | fork `testEndedUSDTInvalidWinner` |
| 0x5969 ended USDT (v2 earlier2) | Arbitrum | `0x5969e2ae7aFBb090c3ac891f67C8A6546dA62251` | 198 USDT | 100 USDT | 0.594 USDT | live bug; NO-GO dispute | per-pool/bundle |
| 6 other v1 current USDT | Arbitrum | `0xa7e2…`, `0x55f6…`, `0x4038…`, `0x7484…`, `0x37fc…`, `0x02d2…` | total 99 USDT (50+9+4×10) | 10 USDT each | 0.297 total (0.15+0.027+0.03×4) | live bug; NO-GO dispute | per-pool/bundle |
| RAIN2 0xa6fd ended | Arbitrum | `0xA6FD82aF0F8f78e36431105704058ed7859bB5A6` | 181,592.38 RAIN | 56,202.0775 RAIN | 544.777 RAIN ($0.905 gross) | live bug; NO-GO (bond > profit) | fork `testRAINPool2InvalidWinner` |
| v1 earlier 0x64c78a | Arbitrum | `0x64c78a44dCFeB47B408934C4430B681e84994F98` | 9 USDT | 20 USDT | 0 fee to proposer (delta = bond) | live bug; zero fee | per-pool |
| 35 v2 earlier USDT + 3 small RAIN v1 | Arbitrum | see `live_state_pin.json` | 358.19 USDT / 1,373 RAIN | 100 USDT / 5,973.86 RAIN each | ~1.07 USDT / ~3.87 RAIN total | live bug; economically negative after bond/DEX/dispute | probe + scan |
| Other protocols/reports | — | — | — | — | $0 | no duplicate/overlap; only EX-70 Rain; Rain reservoir 0 per dossier not relied on | grep/INDEX |

- **Duplicate/overlap check:** searched `extractables/`, `pocs/INDEX.csv`, existing reports: only EX-70 for Rain; no other EX targets these pools. All 53 non-AI pools have owner as voter; no zero-voter pool.

## 7. Timing, locks and maturity

- **Gate:** 2-hour `DISPUTE_WINDOW=7200 s` between permissionless `closePool(...)` and `claim()`; no oracle/epoch/keeper gate for closing ended pools (all ended; live pool only requires `block.timestamp > startTime` and can be closed now); claim requires `block.timestamp > endTime + 7200` where closePool overwrites endTime=now. Cannot shorten; `tooEarly()` only resolver; secondary early-exit none.
- **Best execution window:** any time now; all 53 pools unfinalized. Owners can dispute within 2 h after close; risk is highest for high-profile big RAIN pool (owner holds 749,770 votes, ~50% of total) and live pool (owner holds 10M/10M/10M). No way to manufacture owner inactivity.
- **Locks >24h:** none; `maturity_days=0.0833` (2 h), earliest claim from pin **`2026-12-22T03:11:19Z`**. If one waits for claim and then another batch, 2 h per batch; no 24 h maturity.
- **Dated calendar (UTC):**
  - `T0 2026-12-22 01:11:19` — pin `535522070`: preflight state, bond quotes.
  - `T0+1 min` — dry-run on fork (`./run.sh --dry-run`); confirm `dry_run_usdt_profit=6542010`, `dry_run_rain_profit=2592445219213888755000`.
  - `T0+~5–10 min` — fund 0.20 ETH via Relay / acquire 183 USDT + 56,202.0775 RAIN; broadcast `--broadcast-close` (**NO-GO: do not broadcast expecting profit**).
  - `T0+2 h` (`03:11:19`) — dispute window ends if no owner/voter calls `openDispute()`; broadcast `--broadcast-claim`; claim returns bonds + fees; sweep.
  - `T0+~2 h 10 min` — sell RAIN/USDT → WETH/ETH, Relay back to Ethereum (~3 min); or keep on Arbitrum.
  - If disputed at any time in 2 h: STOP; bond is lost to dispute resolver; do not claim expecting fee.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: one of 53 owners/voters calls `openDispute()` in 2h (owner is voter 53/53) | **H** (owner has funds at stake; 2h public window) | **H** (lose 10–100 USDT or 56,202 RAIN ~$93; profit 0) | Cannot mitigate: `tooEarly` resolver-only; no permissionless way to remove votes/stop dispute; multi-pool diversification multiplies exposure | Decisive NO-GO; expected value negative; worst-case all selected bonds ~$277 |
| Smart contract: `closePool` reverts due bond quote drift / already finalized / resolverIsAI | M | M | Preflight `poolFinalized/resolverIsAI/allFunds`; `EX70_RAIN_IN` buffer (use 57,000 RAIN); batch revert gas only | Gas ~$0.3; tokens recoverable via sweep |
| Market: RAIN price/liquidity/slippage; 0.3% pool $49.6k | M | M | Live Quoter quotes; selected size 56k RAIN (~$94) small vs $49.6k; buy/sell roundtrip $2.68 net; use exact/55k buffer, check quote fresh | ±$1–2; lower RAIN price lowers bond USD but also profit USD; 24h volume $9.2k |
| Execution: 2h wait, nonce/key handling, gas spike, RPC failure | M | H | Dry-run; key only env; use direct sequencer/trusted RPC; wait 7202s; preflight; executor only beneficiary | If claim fails after dispute/state, bonds stuck in pool until resolver/tooEarly; loss up to bonds |
| MEV/front-run/copycat | M | M | Arbitrum no public mempool/PGA; submit direct sequencer/RPC; one batch close tx; competitive priority fee; no partial state | Copycat closes pool first → fee lost (gas ~$0.3); no private relay |
| Bridge: Relay solver failure/delay; official 7-day fallback | L | L | Relay fees ~$0.35 round-trip; official L1GatewayRouter fallback (~7d) or CEX; keep on Arbitrum if bridge down | Bounded ~$295 round-trip; fallback recoverable |
| Regulatory/legal: deliberate freeze of 95% `winningPoolShare` (~$2.9k user funds across pools) for $8.18 best-case; griefing/malicious harm | M | H | Cannot mitigate legally; no legitimate governance/mandate; selected set still freezes ~820,941 RAIN + user USDT; avoid broadcasting | Legal/operational/regulatory risk dominates; NO-GO |
| Counterparty/admin: pool owner/resolver/disputeResolver control; owner can dispute or tooEarly; resolver/off-chain oracle | **H** | **H** | No mitigation; verified owner voter 53/53; dispute resolver will choose valid option likely refunding disputer | Decisive dependency; owner action kills trade |
| Token behavior: RAIN ERC20 burn/transfer, USDT proxy | L | L | Verified fork claims and sweeps; standard ERC20; approve max; `RainToken.burn` works on platform share | Low; approval scoped to executor/max per pool, executor swept |
| Worst-case loss | — | — | Selected set bonds at risk: 183 USDT + 56,202 RAIN (~$93.4) = ~$276.4 + DEX round-trip (~$1.6) + gas ~$0.3 + bridge ~$0.35 if all disputed; one big RAIN dispute ~-$94; one 100-USDT bond dispute ~-$100 | Loss multiple times the $8.18 best-case gain; bounded < $500 |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/src/RainExecutor.sol` (batch close/claim/sweep; beneficiary-only), `broadcast/script/Exploit.s.sol` (dry-run full lifecycle via local deal/prank; broadcast close/claim stages reading `PRIVATE_KEY`), `broadcast/lib/forge-std/` (vendored, not listed in verdict files).
- **Exact commands:** dry-run `RPC_URL=https://arbitrum.gateway.tenderly.co ./run.sh --dry-run`; broadcast (NO-GO; only explicitly accepted risk) set `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_BROADCAST_EX-70`, run `./run.sh --broadcast-close`; wait 7202 s; set `EX70_EXECUTOR`; run `./run.sh --broadcast-claim`. Env names only: `RPC_URL`, `PIN_BLOCK`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX70_STAGE`, `EX70_EXECUTOR`, `EX70_USDT_IN`, `EX70_RAIN_IN`, `DRY_RUN`.
- **Preflight / expected dry-run output:** chainId `42161`; live/bigRain/0x729b `poolFinalized()=false`; `Script ran successfully`; logs:
  `dry_run_usdt_final 189542010`, `dry_run_usdt_profit 6542010` (6.542010 USDT), `dry_run_rain_final 58794522721858627574929`, `dry_run_rain_profit 2592445219213888755000` (2,592.445219 RAIN); `dry_run_executor` address; no tx/broadcast/key.
- **Abort conditions:** wrong chain; any target finalized/resolverIsAI/allFunds changed; sender token balance < `EX70_USDT_IN`/`EX70_RAIN_IN`; `EX70_RAIN_IN < 56,202.0775 RAIN`; missing confirmation/key/executor; claim before 7202 s; any `OpenDispute` event => do not claim/profit; script requires USDT profit > 6.5 USDT and RAIN profit > 2,500 RAIN on dry-run.
- **Fork/simulation evidence:** `evidence/fork_test.log` (6 live/claim tests + 3 dispute tests + bundle gas/PnL + per-pool deltas), test sources `evidence/fork_test_*.t.sol`, `evidence/RainExecutor.evidence.sol`, `evidence/broadcast_dryrun.log`.
- **Private-mempool submission:** Arbitrum PGA/no public mempool; direct `https://arb1-sequencer.arbitrum.io/rpc` raw tx or trusted RPC/own node; close batch in one tx; claim batch after 2 h; no Flashbots relay on Arbitrum.
- **Rollback/exit if first phase lands but second fails:** close phase is separate atomic `closeInvalid`/`closeLive` calls (deploy and token transfers precede; failed close leaves tokens in executor recoverable by beneficiary `sweep`/retry). Claim phase after 2 h is one atomic `claimAll`; if one pool disputed, exclude it/claim others; disputed pool bond is lost to dispute resolver, not recoverable; undisputed pools refund bonds + 0.3% fees; sweep then sell/bridge. If close transaction reverts, no state change; gas only. If claim reverts, bonds remain in pools; resolver-only `tooEarly` can reset; no attacker recovery of disputed bond.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.**
- **Decisive numbers:** live bug verified (53/53 pools; `closePool(999)` works; 0x729b +1.192948 USDT, live +4.458062 USDT, big RAIN +2,592.445 RAIN/$4.31 gross). But **all 53/53 owners are voters**; fork disputes cause attacker losses **`-10 USDT`**, **`-56,202.0775 RAIN (~$93.4)`**, **`-13 USDT`**; best-case no-dispute selected-set net **`~$8.18`** (min capital `~$277.82`), **expected/risk-adjusted negative** (`~-$5` at 5% per-pool dispute probability; any single dispute > total profit). Best single target `< $5`; dossier's `$4.3k` RAIN valuation is off by 1000×; dossier bond $520 is wrong (`$4,100` all-52 parallel). The 2h wait cannot be bypassed (`tooEarly` resolver-only).
- **Why NO-GO:** requires all pool owners/voters (including the 53/53 owner-voters) to remain inactive for 2 h after a public on-chain proposal; that is a victim-inaction dependency, not a permissionless trigger. Bonds are 10–100 USDT / 56,202 RAIN, so one dispute erases profit and creates large losses; deliberate freezing of ~95% user funds (~`$2.9k` across pools) for ~$8 best-case also creates legal/operational risk. **What would flip to GO:** a pool with zero voters (none exist at pin), or a permissionless way to prevent/neutralize `openDispute`/shorten the 2h window (none), or owners/voters provably unable to act plus risk acceptance; or bond capped to dust with guaranteed no dispute. As is, NO-GO.
- **Residual caveats for parent:** bug is genuine and live; complete guarded package supplied despite NO-GO. Exact dispute probability is unobservable; our EV illustration uses 5%/10% per-pool and should not be read as a forecast.

## 11. Evidence index

- `evidence/live_state_pin.json` — pin 535522070 header/hash, total pools, 219 unfinalized, all 53 vulnerable non-AI pools with allFunds/balances/facet/state/owner-voter/measured bond, aggregate token balances, facet code hashes, raw key-pool calls.
- `evidence/live_state_pin.json` + `evidence/siblings_table.md` — full 53-pool sibling/duplicate table and classification.
- `evidence/fork_test.log` — combined final Foundry fork logs: `RainLive.t.sol` (6 PASS: live early-close 4.458062 USDT, 0x729b 1.192948 USDT, RAIN pool 2,592.445219 RAIN, RAIN2 544.777146 RAIN, claim-before-window revert, double-close revert), `RainDispute.t.sol` (3 PASS: owner dispute causes -10 USDT / -56,202.0775 RAIN / -13 USDT), `RainBundleFinal.t.sol` (close gas 4,179,666 + claim/sweep 5,044,705; USDT/RAIN PnL), `RainPerPool.t.sol` (per-pool deltas incl 0x64c78a zero fee).
- `evidence/fork_test_live.t.sol`, `fork_test_dispute.t.sol`, `fork_test_bundle.t.sol`, `fork_test_perpool.t.sol`, `RainExecutor.evidence.sol` — test/source copies.
- `evidence/broadcast_dryrun.log` — `./run.sh --dry-run` at pin 535522070: full lifecycle logs, no broadcast/key.
- `evidence/calculations.json` / `calculations.md` — bonds, profits, USD, DEX/bridge/gas costs, loopability, maturity.
- `evidence/bridge_quotes.json` — raw Relay ETH→Arbitrum 0.20 ETH and Arbitrum→ETH 0.196 ETH quotes, DEX/RAIN quotes, official bridge note.
- `evidence/dispute_risk.md` — 53/53 owner-voter evidence and fork dispute loss proofs.
- `evidence/source_verification.md` — verified facet code hashes/source excerpts, dossier corrections.
- `evidence/final_live_recheck.json` — post-pin latest recheck 2026-12-22T01:58:59Z at Arbitrum block 535531570: live/big RAIN/0x729b still unfinalized with same allFunds/balances.
- `evidence/unverified_blockers.md` — exact `UNVERIFIED` items / blockers.
