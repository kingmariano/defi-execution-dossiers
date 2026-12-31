# EX-47 — Flock Manager — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:12:18Z / Robinhood Chain block 143743370
**Dossier:** `extractables/conditional/EX-47-flock-manager-jit-reward-capture.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Flock Manager's `FlockManagerVault` / `GigaFlockVault` JIT reward-capture bug is **real and still live** at Robinhood Chain block **143,743,370** (chainId 4663, 2026-12-22T01:12:18Z): `reinvest()` is EOA-only (`msg.sender == tx.origin || reinvestorEnabled`), `WITHDRAW_FEE=0`, no lock, no per-user reward debt, and freshly minted shares share in the harvested/compounded 93% while the EOA caller also gets the 2% bounty.
- **However, live extractable value is far below $5.** At the pinned block pending rewards across all four vaults are only **$1.719** total: 3.2358 UP ($0.2850), 0.4437 UP ($0.0391), 0.4483 UP ($0.0395), and 990.99 GIGA ($1.3557). The theoretical ceiling with unlimited capital (95% of pending) is **$1.633 gross** (~**$1.48 after measured gas**).
- **$500 budget fork result:** cycling $500 sequentially through all four vaults yields **$0.1611 gross**, while measured 3-tx gas per vault is **5,039,052 gas = 0.0001009 ETH = $0.1496** at 0.020022 gwei and $1482.41/ETH, leaving **$0.0115** before LP acquisition. Acquiring LP from ETH (30 bps pool fees both ways + add/remove liquidity + price impact, especially GIGA's $4.9k-TVL pool) costs **>$1.5 per vault**, making the $500 trade net negative. **NO-GO.**
- **Dossier 1-day numbers are not live-realizable.** Keepers call `reinvest()` at median intervals **2,937s (49m) UP/WETH**, **8,497s (2.36h) UP/USDG**, **4,635s (1.29h) GIGA**, **164,852s (45.8h) WETH/RVH**, resetting pending rewards. The dossier's $14.61/$13.78 assumed 24h of uninterrupted accrual; live pending never accumulates that long. Even ignoring keepers, one unharvested day gives only ~$3.5/day with $500 (below $5), and needs **$4.9k–$18.5k per vault** (`X=B`) to reach ~$25/day total on **$36.15k** capital.
- **Atomic flashloans are impossible** because `reinvest()` rejects contract callers (`msg.sender != tx.origin`); non-atomic own capital only. Scaling X=B across all vaults (`X=$36,152`) still captures only $0.834 immediately at the pin; the 95% ceiling with ~$351k reusable capital is $1.63. Category: **`no_go`**.

## 1. Dossier re-derivation against live state

### Protocol / chain / deployment
- Chain: Robinhood Chain, chainId **4663**; native gas token ETH; block time ~100ms (PGA rounds). Pinned header at block **143743370**: `0xbcd4dfe57ec46bd9bf221c3af585dbf43db11721e1b1910bacebd7c8bcae33e3`, timestamp 1797901938 (2026-12-22T01:12:18Z), L1 block `0x19724c8`, baseFee **20,022,000 wei**, gasUsed 271,587. Latest observed while checking: block **143,758,067** (2026-12-22T01:40:12Z, `0xbd5cb2...`), chain live.
- Deployed code hashes at pin (and identical at dossier pin block 143439600 and latest for vaults; verified via `eth_getCode`; evidence `pinned_header_and_codehash.json`):
  - `FlockManagerVault` (UP/WETH, WETH/RVH, UP/USDG): size **24,228 B**, live keccak `0x64b0af8e09b84dfde37f989c39ce687a3dc8b54d34791d737e8c67548f68671a` (dossier listed `0x5de89069…` for the same 24,228 B — **dossier hash discrepancy**, unchanged across all three blocks; see difference table).
  - `GigaFlockVault`: size **22,991 B**, live keccak `0x39170a5a084abf8e676ef189242bc8b2f22f7207d7e529ac4fb901f434ed3be1` (dossier `0x47217668…`; same size 22,991 B).
  - Gauge (UP) `0x5710…`: 6,383 B, `0xf7f93c31…`; ClassicChef `0xca4e…`: 6,012 B, `0xe8f5db7a…`; factory owner `0x097ba31b…` unchanged; `allVaultsLength()` = 3 (V1 factory) and 1 (Giga factory), v0 factory = 2 (dust).
- Addresses verified live: WETH/UP `0x46a22e09662b952f952B4896281C6f1d28349c8D` (LP `0x8697…`, gauge `0x5710…`); WETH/RVH `0xe599c891839804292ed2776ccb7a6335f91bc459` (LP `0xfbb3…`, gauge `0xf0a1…`); UP/USDG `0x3ba2e57660ef84c8431b374d3684d2510f897ac0` (LP `0x8708…`, gauge `0xd36e…`); Giga evaUSDC/RVH `0x8f3EA5D1333971F38026E04747D985748385F645` (LP `0xc27e…`, chef `0xca4e…`, pid 8, GIGA `0x5baa…`). Pair/swap pools: WETH/USDG `0xae92…`, WETH/RVH `0xfbb3…`, UP/USDG `0x8708…`, WETH/UP `0x8697…`; Giga ClassicPool `0xc27e…` fee 3000/1e6.

### Exact bug path in deployed verified source
- `FlockManagerVault._update()` sets `totalBalance = gauge.balanceOf(this)` (excludes pending gauge rewards). `exchangeRate() = totalBalance*1e18/totalSupply`. `mint()` computes shares using pre-harvest `exchangeRate()`; `deposit(amount)` transfers LP and mints shares. `reinvest()` at lines 413–453:
  - `require(msg.sender == tx.origin || reinvestorEnabled[msg.sender], "FlockManager: NOT_ALLOWED")`;
  - `_getReward()` calls `gauge.getReward(this)`; then `bounty = reward * REINVEST_BOUNTY / 1e18` (2%, live `20000000000000000`), `fee = reward * REINVEST_FEE / 1e18` (5%, live `50000000000000000`), 93% swapped to LP and deposited into gauge; all existing + newly minted shares benefit from the 93%; caller gets bounty.
  - `withdraw(shares)` burns shares and redeems at current exchange rate; `WITHDRAW_FEE=0` live; no lock.
- `GigaFlockVault.reinvest()` (lines 313–345) has the same `tx.origin` guard, same 2%/5% split, swaps GIGA via `FlockRewardSwapper` 3-hop route (GIGA→USDG→WETH→RVH; fees 1%+0.01%+1%), and adds liquidity to the ClassicPool; `exited()` false; `pendingReward()` returns 990.9906 GIGA at pin.
- Live parameters at pin: all four `WITHDRAW_FEE()=0`, `REINVEST_BOUNTY=0.02e18`, `REINVEST_FEE=0.05e18`, `maxSlippageBps=500`, `twapGuardEnabled=true`; all three normal gauges `isAlive()` true; `reinvestorList` contains only `0xa84c57…` (not the attacker), but the `tx.origin` EOA path is open.
- Raw reads illustrating live state (full raw in `evidence/raw_rpc_reads_pinned.json`): `UP_GAUGE.earned(UP_WETH) = 0x2ce8… = 3,235,757,924,351,050,986 wei UP`; `RVH_GAUGE.earned = 443,720,945,994,610,518 wei UP`; `USDG_GAUGE.earned = 448,274,944,336,118,176 wei UP`; `GIGA_VALUT.pendingReward() = 990,990,570,096,421,019,555 wei GIGA`; `GIGA totalBalance=0.052271 LP`; `UP_WETH totalBalance=808.0017 LP`, `exchangeRate=1.379482214545701617e18`.

### Live state / difference table (dossier claim vs pin 143743370)

| Item | Dossier (pin 143439600 / text) | Live at pin 143743370 | Difference / finding |
|---|---:|---:|---|
| Pinned block/time | 143439600 / 2026-12-21 15:54:17Z | 143743370 / 2026-12-22 01:12:18Z | +303,770 blocks (~8.5h), +278k-303k blocks later; chain live |
| `UP/WETH` code hash | `0x5de89069…` (24,228 B) | `0x64b0af8e…` (24,228 B) | Same size, different keccak; **identical across 143439600 / 143743370 / latest**, so code did not change after dossier; dossier hash appears miscomputed (exact cause UNVERIFIED) |
| `GigaFlockVault` code hash | `0x47217668…` (22,991 B) | `0x39170a5a…` (22,991 B) | Same size, different hash; unchanged across all blocks; dossier discrepancy |
| WETH/UP `totalBalance` | 807.5541 LP | **808.0017 LP** | +0.4476 LP (yield/harvest); live B_usd **$18,475.10** vs dossier $19,060 (LP price $22.865 vs dossier $23.60) |
| WETH/UP pending | 0.3895 UP at pin; 330.29 UP after 1d warp | **3.2358 UP ($0.2850)** | Live pending is 0.98% of dossier 1-day value; keeper harvested in between |
| WETH/UP `rewardRate`/daily | dossier implied ~330 UP/day ($31.06) | **330.07 UP/day ($29.08)** | Similar rate; UP price $0.08809 vs dossier $0.09404 |
| GIGA pending | 293.60 GIGA at pin; 21,035 after 1d warp | **990.99 GIGA ($1.3557)** | Live pending accrued since last keeper at 23:18 UTC; **daily rate 7,166.5 GIGA ($9.80)** vs dossier 20,779 GIGA/day ($28.5) — **~2.9× lower** |
| WETH/RVH pending | (not quantified) | **0.4437 UP ($0.0391)**; daily $0.7709 | live low-reward vault; 2 Reinvest events, median 45.8h |
| UP/USDG pending | (not quantified) | **0.4483 UP ($0.0395)**; daily $10.215 | live vault; median reinvest 2.36h |
| GIGA B / LP price | 0.052181 LP / $95,236.19 | **0.052271 LP / $94,059.95** (B_usd $4,916.63) | live LP price slightly lower |
| Combined X=B 1-day | $28.38 on ~$24.03k | All-four X=B **~$25.0/day if unharvested** on $36,152; at live pending **$0.834** | Dossier used 2 vaults and 2.9× higher GIGA rate; keepers reset pending |
| Keeper behaviour | “race keeper; no atomic flashloan” | **Confirmed active keepers**: 76 Reinvest events UP/WETH in 2M blocks, median 2937s; 28 UP/USDG median 8497s; 25 GIGA median 4635s; 2 WETH/RVH median 164852s; callers `0x3a06…`, `0x734c…` | Dossier caveat is decisive live blocker |
| Owner/centralization | single owner EOA `0x097ba31b…` | unchanged (`owner()`); factory vault counts unchanged (3+1+2 v0) | live owner can change fees/bounty/slippage/TWAP guard; not used |
| `WITHDRAW_FEE`, bounty, fee | 0, 2%, 5% | 0, 2%, 5% | unchanged |

**Is the bug still present/reachable?** Yes: all four vaults are live, same source logic, EOA `reinvest()` path open, `WITHDRAW_FEE=0`, gauges alive, pending >0, and fork execution at pin succeeded for all four vaults (9/9 tests pass including negative controls). It is not fixed, upgraded, paused, or emptied.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum bridge `https://portal.arbitrum.io/bridge?destinationChain=robinhood-chain&sourceChain=ethereum`; deposit **~10 minutes**; no protocol fee beyond **Ethereum L1 gas + L2 retryable gas**; practical minimum must cover gas (no hard floor; small deposits possible; retry ticket manually redeemable for 7 days if L2 leg fails). Fallbacks per Robinhood docs: Relay (seconds), Across (seconds), LiFi/0x cross-chain swaps (seconds–minutes), Stargate/LayerZero OFT (minutes, token routes) and Chainlink CCIP/Transporter. Gas token is **ETH**; wrap via WETH `0x0bd7d308f8e1639fab988df18a8011f41eacad73` `deposit()`.
- **Gas-token + token acquisition:** deposit ETH → native ETH on Robinhood; wrap to WETH; acquire paired tokens via Robinhood DEX (factory `0xfa5429aeba338bea2bfcc1b9a889862ee395bc28`; pools WETH/USDG `0xae92…`, UP/USDG `0x8708…`, WETH/RVH `0xfbb3…`; pool fee getFee=30 bps (0.30%); Giga ClassicPool fee 3000/1e6=0.30%).
  - WETH/UP LP: swap ~half WETH→UP (0.30% fee) + addLiquidity/mint; after JIT withdraw LP, burn and swap UP→WETH (0.30%). Round-trip fee >0.30% of swapped notional + gas; ~**$1.50 on $500** plus price impact.
  - UP/USDG LP: acquire USDG via WETH/USDG or bridge; swap/create LP; Giga LP: acquire evaUSDC + RVH; pool TVL only **$4,928** so $500 round-trip moves price materially (~several % => >$20–$25 impact in the thin pool).
- **Robinhood Chain → ETH:** canonical Arbitrum withdrawal: initiate on Robinhood, **7-day challenge period**, claim on Ethereum and pay L1 gas. At checked Ethereum base fee 53.6M wei / gasPrice 57.65M wei (~0.058 gwei), claim gas for ~200k is ~$0.02; protocol fee = gas only. Fallbacks: Relay/Across/LiFi (seconds–minutes, ~0.1–1% + minimum fees), swap LP→WETH→ETH before bridging. Swap/burn LP back to paired tokens incurs the same 0.30%+ fees.
- **Fallback assessment / net:** canonical is cheapest in fees but 7 days; fast bridges are seconds-minutes but fixed/intent fees exceed the $0.16 gross profit. **At the pin no size/route is net positive from an ETH treasury:** $500 gross $0.161 − measured gas $0.150 = $0.011 before >$1.5 LP acquisition; with all-in acquisition/bridge the net is negative (~−$1.5 to −$25 at $500). Even if user already owns LP, net $0.011 is below $5 and any bridge/fee wipes it out. Exact fast-bridge quote was not obtained (`UNVERIFIED`, Relay API 400 / LiFi 429), but even a $0.10 bridge fee exceeds $0.011; canonical requires 7 days. Full route JSON: `evidence/bridge_mempool_siblings.json`.

## 3. Private mempool / front-running

- **Robinhood Chain is an Arbitrum Orbit chain with a private sequencer mempool** (docs: “The mempool stays private. PGA does not give anybody the ability to see or reorder other users' pending transactions”). Ordering is **Priority Gas Auction (PGA)** by EIP-1559 `maxPriorityFeePerGas` tip per 100ms block (base fee floor 0.02 gwei; ties by arrival). **No Flashbots/MEV Blocker/private relay exists or is needed.** Submit directly to the sequencer RPC (`https://rpc.mainnet.chain.robinhood.com`) with `maxPriorityFeePerGas` tip (e.g., 0.05 gwei) and `maxFeePerGas` covering base+tip.
- **Sequencer Fast Feed** is post-execution only (~10ms before public feed; tickets cost min 0.0007 WETH per 1-hour round, max 200/round, grandfather window); it cannot see pending txs and gives no pre-execution edge.
- **Copycat/front-run analysis:** the attack is 3 sequential EOA txs (`approve` optional, `deposit`, `reinvest`, `withdraw`). Because the mempool is private, a searcher/keeper cannot see the deposit before it lands. After the deposit block is public, a copycat/keeper could call `reinvest()` from its own EOA; that only pays the 2% bounty (attacker's shares still receive the 93% share pro-rata). A copycat who wants the JIT share would need to deposit its own X before `reinvest` in the next 100ms round; with low pending value (~$1.7 total) and attacker's own EOA path, **risk is low–medium**; mitigate by sending approve+deposit+reinvest+withdraw back-to-back with a priority tip, or deposit only when pending exceeds threshold. `reinvest()` itself is permissionless so the 2% bounty is contestable (keepers already earn it).
- **EOA-only lock:** `reinvest()` rejects contract callers even in the same tx; no flashloan/contract batch possible. Therefore a contract cannot atomically deposit-borrow-reinvest-withdraw on the EOA's behalf.

## 4. Flashloan feasibility

All hypotheses tested and math:

| Hypothesis | Provider / asset / amount | Fee | Feasible? | Proof / reason |
|---|---|---|---|---|
| Atomic flashloan of target LP → deposit → reinvest → withdraw → repay | Aave V3 / Balancer / Uniswap V3 on Robinhood (none verified needed) | ~0.05–0.09% | **NO** | `reinvest()` requires `msg.sender == tx.origin || reinvestorEnabled[msg.sender]`. Any flashloan callback executes in a contract (`msg.sender` = contract, `tx.origin` = EOA), so `reinvest()` reverts `FlockManager: NOT_ALLOWED`; an EOA cannot execute calls inside a contract callback. Fork negative test `testNegContractCallerReverts` passes (revert). Dossier's own caveat confirmed. |
| Acquisition-only flashloan (borrow tokens to mint LP) | Any lender | — | **NO** | Still requires EOA to hold LP during deposit/reinvest; cannot deliver flashloaned tokens into EOA atomically and call vault from EOA inside callback. |
| LP/receipt token flashloan (borrow vault shares/LP) | No live lender/asset with vault-share LP market found; FlockLend accepts vault shares as collateral not flash lender | — | **NO / NVE** | No flash-mint/ERC-3156 source for the vault shares; same tx.origin block. |
| Collateralized loop (deposit vault shares as collateral, borrow more LP) | FlockLend Collateral/Borrowable `0x8F50…` markets | interest + LTV | **NO (economically / >$500)** | Needs own collateral >$500; borrowing LP cannot be repaid from $0.16 pending; LTV haircut and interest dominate; oracle/admin gated; no free atomic loop. |
| Non-atomic substitute (own capital, 3 EOA txs, no lock) | Own LP capital recovered immediately | 0 protocol fee | **Feasible mechanics but uneconomic** | Fork tests prove deposit/reinvest/withdraw works for all four vaults (9/9 pass). At $500 gross $0.1611, gas $0.1496, LP acquisition >$1.5 → net negative. |

**Verdict:** Flashloan **unnecessary/impossible** for atomic extraction (tx.origin guard); capital is **not dust** for meaningful share (X=B requires $4.9k–$18.5k per vault), but even unlimited capital cannot extract $5 at live pending. No flashloan provider/fee applies (fee_usd 0).

## 5. Minimum capital and loopability

- **All-in capital at $500 (tested):** principal $500 + measured gas $0.150 (5,039,052 gas across 4 vaults; approval txs add ~0.006) + LP acquisition round-trip ≥$1.5 per $500 vault (0.30%×2 on swapped half; thin Giga pool much more) + bridge/deposit gas (~$0.02 canonical, or fast bridge >$0.5). Upfront >$500.0 fits the $500 wallet only if funds are already LP on-chain; if acquiring LP from ETH treasury, all-in >$501.5–$506 and execution is net negative.
- **Cost table (pin 143743370, fork-measured gross):**

| Vault | X=$500 raw | Pending at pin | Gross at $500 | Gas used (3 calls) | Gas $ @0.020022 gwei, $1482.41/ETH | Net before LP acquisition |
|---|---:|---:|---:|---:|---:|---:|
| UP/WETH | 21,867,315,500,040,372,224 | 3.2358 UP ($0.2850) | $0.012674 | 1,068,258 | $0.0317 | −$0.0190 |
| WETH/RVH | 138,055,111,676,322,201,600 | 0.4437 UP ($0.0391) | $0.003223 | 1,337,046 | $0.0397 | −$0.0365 |
| UP/USDG | 1,020,219,824 | 0.4483 UP ($0.0395) | $0.003676 | 1,087,587 | $0.0323 | −$0.0286 |
| GIGA | 5,315,758,745,232,670 | 990.99 GIGA ($1.3557) | $0.141503 | 1,547,161 | $0.0459 | +$0.0956 |
| **Total (reused $500)** | — | **$1.7193** | **$0.161075** | **5,039,052** | **$0.1496** | **+$0.0115 before LP mint/burn; negative after >$1.5 acquisition** |

- **Scaling / capital gate (X=B, from live formulas and fork X=B tests):**
  - UP/WETH B=$18,475 → X=B profit at pin **$0.1380** (fork exact), 1-day unharvested ~$14.24/day.
  - GIGA B=$4,916.63 → X=B profit at pin **$0.6467** (fork exact), 1-day ~$5.41/day.
  - UP/USDG B=$5,851 → X=B 1-day ~$4.97/day; WETH/RVH B=$6,909 → ~$0.39/day.
  - Total X=B all four = **$36,152**; immediate profit at pin **$0.834**; 1-day unharvested ~**$25.0**; keepers harvest hourly so pending never realizes.
  - **Unlimited capital immediate ceiling:** 95% × $1.7193 = **$1.633** gross; after ~5.04M gas ($0.15) = **~$1.48**. Even capturing 99.99% cannot reach $5 at current pending.
- **Binding constraint:** live **pending reward value** ($1.72) × (share+2% bounty) is the binding cap, not capital alone; keeper cadence keeps pending small; tx.origin blocks leverage/flashloans.
- **Loopability:** capital is not locked and recovery is same-block/3-tx (no decay/lock in principal); however repeating profit requires new reward accrual and beating/racing keepers; calling `reinvest` often pays ~$0.03–0.046 gas per vault per cycle, while per-cycle capture at $500 is cents. With keepers at 49m/1.29h/2.36h, a loop every keeper interval yields at most ~$0.16 per pass if pending happens to accumulate for the full interval; repeating $500 gross daily at current emissions = **$3.35/day** (`$29.08×(.02634×.93+.02) + $0.771×(.06746×.93+.02) + $10.215×(.07872×.93+.02) + $9.804×(.09231×.93+.02)`) only if the attacker wins every interval and pays ~$1–2/day gas; **< $5/day and keeper-race dependent**, not a trivial loop. Reward streams end ~1.95d (UP gauges) / 6.95d (GIGA) unless re-voted, so total remaining emission value is bounded.

## 6. Maximum profit and siblings

- **Live-liquidity-capped optimized max profit at pin:** pending total $1.7193 → 95% capture ceiling **$1.633 gross** / **~$1.48 net after gas** with ~$351k reusable capital (19×B UP/WETH) and no LP acquisition cost (if acquiring LP, costs are thousands). With $500 recycled, **$0.161 gross / $0.012 after gas before LP acquisition**. No size yields ≥$5 at current state.
- **Sibling table (all Flock vaults found; factory counts + owner lineage verified live):**

| Target | Chain | Address | TVL / liquidity | Pending / extractable at pin | Status / evidence |
|---|---|---|---|---:|---|
| WETH/UP FlockManagerVault | Robinhood | `0x46a22e09662b952f952B4896281C6f1d28349c8D` | B=808.00 LP; TVL $18,475; pool TVL $198,102 | $0.2850 pending; $0.138 X=B; $0.013 at $500 | Live vulnerable; same code; fork-tested; keeper median 49m |
| WETH/RVH FlockManagerVault | Robinhood | `0xe599c891839804292ed2776ccb7a6335f91bc459` | B=1,907.74 LP; TVL $6,909; pool TVL $6,985 | $0.0391 pending; $0.0032 at $500 | Live vulnerable; same code; fork-tested; low reward stream; keeper 45.8h |
| UP/USDG FlockManagerVault | Robinhood | `0x3ba2e57660ef84c8431b374d3684d2510f897ac0` | B=1.1939e-8 LP units; TVL $5,851; pool TVL $96,121 | $0.0395 pending; $0.0037 at $500 | Live vulnerable; same code; fork-tested; keeper 2.36h |
| Giga evaUSDC/RVH GigaFlockVault | Robinhood | `0x8f3EA5D1333971F38026E04747D985748385F645` | B=0.052271 LP; TVL $4,917; pool TVL $4,928 | $1.3557 pending; $0.6467 X=B; $0.1415 at $500 | Live vulnerable; same code; fork-tested; keeper 1.29h; GIGA daily rate 7,166.5 (dossier 20,779) |
| v0 FlockManagerVaults | Robinhood | `0xd911df76267184f67bf2b15acf7a7bda452704c1`, `0x68e58125a777b28d5de89a39f85d7b608e86c5d0` | Dust/empty (totalSupply 2001 wei, totalBalance 2002 wei) | ~$0 | Not viable; no reward stream |
| Other chains / factories | — | none | — | $0 | No other deployment found (single Robinhood chain; DefiLlama/adapter + owner lineage). No cross-chain sibling. |
| Other campaign EX overlaps | — | EX-42 Arrowfarm, EX-52 Bunni, EX-63 Quantum, EX-64 LIFT, EX-65 Koala, EX-77 Chisino | different protocols/addresses | none overlap | Duplicate check: no same contract/address/chain; all are distinct JIT/yield mechanisms; no duplicate dossier. |

- **Arithmetic shown:** `profit(X)= (X/(B+X))*0.93*P + 0.02*P` per vault for pending value P (actual fork measured lower/equal due swap slippage; e.g., UP_WETH $500 gave $0.012674 vs formula $0.0127). Total pending `3.2358*0.088091 + 0.4437*0.088091 + 0.4483*0.088091 + 990.9906*0.001368 = $1.7193`.
- **Dossier wrong/where:** (1) dossier's 1-day profit assumes 24h uninterrupted accrual; live keepers harvest every 49m/1.29h/2.36h; (2) GIGA daily reward 7,166.5 vs 20,779 (~2.9× lower) and GIGA LP price $94,060 vs $95,236; (3) 24,228 B/22,991 B code hashes differ from dossier's listed hashes (files unchanged at dossier pin/latest); (4) combined X=B 1-day all-four ≈$25 not $28.38; (5) immediate combined pending is $1.719, so 1-day scenario not live; (6) dossier's "LP price $23.60" vs live $22.87 (minor).

## 7. Timing, locks and maturity

- **Best execution window:** none large now. `reinvest()` can be called permissionlessly at any block by EOA; pending only grows between keeper harvests; observed keepers:
  - UP/WETH: 76 Reinvest events in last 2M blocks; median **2,937s (~49m)**, min 0s (back-to-back), max 5,748s; callers `0x3a06a6…`, `0x4da6…`.
  - UP/USDG: 28 events; median **8,497s (~2.36h)**, range 7,724–10,811s; caller `0x3a06…`.
  - GIGA: 25 events; median **4,635s (~1.29h)**, range 4,030–32,748s; callers `0x734c…`, `0x3a06…`.
  - WETH/RVH: 2 events; interval **164,852s (~45.8h)**; tiny reward.
- **Reward stream end dates (live):** UP gauges `periodFinish() = 1798070400` = **2026-12-24T02:13:20Z** (1.95 days after pin); GIGA `getLatestPeriodInfo.endTime = 1798502608` = **2026-12-29T00:03:28Z** (6.95 days). After these, streams stop unless voter notifies new epochs; no guaranteed continuation.
- **Funds locked >24h?** No lock on principal (`WITHDRAW_FEE=0`, withdrawal immediate). Only *waiting* for reward accrual is a timing gate; canonical repatriation 7 days is optional vs fast bridge.
- **Dated calendar (UTC):**
  - T0 = **2026-12-22T01:12:18Z** pin; attack possible immediately (3 txs) if keeper has not harvested.
  - T0+~49m (UP/WETH) / +~1.29h (GIGA) / +~2.36h (UP/USDG): next expected keeper harvest resets pending; attacker value resets.
  - Rewards accrue at $29.08 + $0.77 + $10.22 + $9.80 = **$49.9/day** total; to reach pending $5.3 (for 95% capture >$5) requires ~1.7h without keeper; with $500 capital to reach >$5 needs pending ~$47 (~22h without keeper); keepers prevent this.
  - **2026-12-24T02:13:20Z**: UP/WETH, WETH/RVH, UP/USDG reward periods end (unless renewed).
  - **2026-12-29T00:03:28Z**: GIGA reward period ends (unless renewed).
  - Repatriation: fast bridge seconds-minutes after swap (fee > profit); canonical claim after 7-day challenge (~2026-12-29T01:12Z if initiated at T0) with L1 gas.
- **Manufacturable trigger?** The attacker can call `reinvest()` anytime (no permission needed), but has no way to manufacture accrued reward value without paying swap fees and losing more than gained (donating/paying fees only returns 95% at best → negative). So the timing value creation is not permissionlessly manufacturable; it depends on organic reward accrual and keeper lull. Not `triggerable_conditional` in the "treat as executable if atomic" sense; and expected net now remains <$5 even then.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner changes fees/bounty/slippage/withdraw fee (max 100 bps) or disables TWAP guard; owner single EOA | M | M | Read params immediately before tx; WITHDRAW_FEE currently 0; max fee 1% caps theft; owner cannot upgrade vault bytecode | Parameter-change/front-run risk; owner trust |
| Smart contract: reinvest reverts on TWAP/slippage guard (`maxSlippageBps=500`, granularity 4) or no route; GIGA swapper route fees/slippage | M | M | Fork sim/`eth_call` before send; skip if pending small; check 3-hop route; handle revert | Gas loss; missed harvest |
| Smart contract: token behaviour/rounding; LP/USDG decimals (10^6 USDG, LP 18 decimals weird supply) | L | L | Use exact raw amounts and live exchangeRate; fork verified | Rounding dust |
| Market: LP/token price moves during deposit→withdraw (~blocks/minutes); GIGA pool only $4.9k TVL; UP/RVH price | M | M | Hold window seconds; already predictable UP/GIGA exposures; don't target GIGA with large X | Price move could exceed $0.16 gross |
| Market: LP acquisition/burn slippage and 30 bps swap fees exceed profit | H | H | User already holds LP? Otherwise round-trip >$1.5 (and >$20 GIGA impact) vs $0.16 gross | **Dominant economic loss** at $500 |
| Execution: keeper harvests first (H: interval 49m–2.36h) | H | H | Beat keeper by calling immediately after deposit/with your own reinvest; private mempool; monitor pending | High chance periodic pending resets to tiny; profit may be 0 |
| Execution: RPC/nonce ordering; 3 sequential txs; approve separate; L1 data fee gas; base fee spike | M | L/M | Send back-to-back, pre-approve LP, simulate, use maxFee high enough; base fee currently 0.02 gwei | Wasted gas (~$0.03–0.15) / partial state (principal still withdrawable) |
| MEV/front-running: copycat JIT or bounty bot; Robinhood no public mempool; PGA tip ordering | L–M | M | Private sequencer mempool; priority tip; atomic-ish sequence; pending value tiny; no contract flashloan | Copycat/keeper can still claim 2% bounty; low profit pool |
| Bridge/cross-chain: canonical 7-day delay; fast bridge fee/minimum > profit; L1 gas; retryable failure | H | M | Keep funds on Robinhood or hold ETH; canonical claim only for larger sums; verify deposit; fallback fast bridge if sizing were viable | Delay; bridge fee may exceed profit |
| Regulatory/legal: none specific (permissionless DeFi vault); LP/reward tokens not screened; sanctions | L | L | No KYC path; no securities claim in this report | Low |
| Counterparty: single factory owner `0x097ba…`, external keepers, Robinhood sequencer/Arbitrum bridge liveness | M | M | Monitor tx inclusion; `isAlive()`/periodFinish checks; no lock means withdraw principal at will | Centralization/sequencer outage |

- **Worst-case loss:** with $500 capital: LP round-trip costs ~$1.5 (UP/WETH) to >$20 (GIGA thin pool) + gas $0.15–0.2 + possible owner fee change (up to 1% = $5) + price movement; principal recoverable by withdraw unless owner/slippage; worst-case ~**$30** (GIGA impact) or ~**$5–$6** on liquid vaults, against best-case gross **$0.16**. With X=B ($36k), worst-case LP/acquisition/owner fee losses could be hundreds of dollars vs $0.83 current max. No borrow/liquidation risk.

## 9. Execution package

- Files in `broadcast/`: `README.md` (commands/env/addresses/expected output/aborts/explorer/bridges/private mempool), `run.sh` (chain-id check, sender print, dry-run default, requires `CONFIRM_BROADCAST=YES`), `submit.sh` (confirmation gate), `foundry.toml`, `script/Reinvest.s.sol` (Foundry script with `vm.startBroadcast`, preflight chainId/vault allowlist/codehash/`WITHDRAW_FEE==0`/LP balance/pending>0; approve→deposit→reinvest→withdraw), `unsigned_txs.json` (unsigned 4-tx plan for UP/WETH $500 at pin, from/nonce placeholders), vendored `lib/forge-std/` (not listed in verdict files).
- Env var names only: `PRIVATE_KEY`, `RPC_URL`, `AMOUNT`, `VAULT` (optional), `CONFIRM_BROADCAST`. No keys/secrets in files.
- Exact commands: see `broadcast/README.md` (`./run.sh` dry-run; `CONFIRM_BROADCAST=YES ./submit.sh` to broadcast from user machine). Script reads `PRIVATE_KEY` via `vm.envUint` and broadcasts from EOA so `tx.origin == msg.sender`; fork tests in `evidence/fork_live_500_and_negative_controls.log` prove all nine cases (4 vaults at $500, 2 at X=B, negative controls: no deposit bounty-only, withdraw without reinvest, contract caller revert).
- Preflight checks/abort conditions: wrong chain; unsupported vault/codehash mismatch; withdraw fee changed; zero/insufficient LP; zero pending; keeper harvest; TWAP/slippage revert; contract caller. Rollback: if deposit lands then reinvest fails/harvested, call `withdraw(shares)`; if withdraw fails, retry; principal not locked. If LP minted solely for trade, burn LP and swap back (cost > profit).
- Private-mempool submission: direct Robinhood sequencer RPC EIP-1559 with tip; no Flashbots/MEV Blocker; see README/routes JSON.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The vulnerability is genuine and live, but at the live pinned state (block 143743370):
1. Total pending across all four vaults is **$1.719**; the absolute ceiling with unlimited capital (95% capture, no acquisition cost) is **$1.633 gross / ~$1.48 after gas** — below the $5 NO-GO threshold.
2. With the **$500** wallet budget, fork-measured gross profit is **$0.1611**; measured gas **$0.1496** leaves **$0.0115** before LP acquisition; acquiring LP costs **≥$1.5** (UP/USDG/WETH pools) to **>$20** (GIGA thin pool), so the executable net is **negative**.
3. The dossier's **$14.61 / $13.78** 1-day profits require X=B capital **$18,475 / $4,917** (and $24k+ combined; all-four $36,152), 24h unharvested accrual, and misstate the live GIGA reward rate by ~2.9×. Live keepers reinvest at median **49m / 1.29h / 2.36h / 45.8h**, preventing pending from reaching the dossier's values.
4. Own-capital **capital gate** + **timing/keeper race** + **tx.origin** (no atomic flashloan) mean there is no atomic, no-wait, ≤$500 profitable execution. Reaching $5 with $500 needs ~22h without keeper harvest (~$47 pending), and even $351k capital can only steal $1.63 now.

**What would flip a NO-GO:** (a) pending rewards rise above ~$5.26 for 95% capture with ≥$19×B capital, or above ~$47 for $500 capital (requires ~22h keeper outage at current $49.9/day accrual — keepers currently prevent this); (b) a lower-fee/greater-capture route or vault parameter change (e.g., higher bounty/fee redistribution) — owner-only, not present; (c) accepting >$500 capital and a keeper-free accrual window (X=B all four ~$36k yields ~$25/day if unharvested, but still timing-dependent); (d) a new vault with materially higher pending/TVL ratio. None is true at pin.

## 11. Evidence index

- `evidence/pinned_header_and_codehash.json` — pinned block header (143743370), latest header, code sizes/hashes for vaults/gauges/chef/factories/LPs at pin.
- `evidence/raw_rpc_reads_pinned.json` — raw JSON-RPC requests/responses at pin for totalBalance/totalSupply/exchangeRate/fees/pending/gauges/factory owner/counts/reserves/routeLength + pinned header.
- `evidence/live_math.json` — live prices (WETH $1482.41, UP $0.08809, RVH $0.002211, GIGA $0.001368), LP prices/TVL, pending, daily emissions, $500 fork profits, gas, X=B results, theoretical ceiling, period finishes.
- `evidence/keeper_reinvest_cadence.json` — Reinvest event cadence/callers/last 10 events for all four vaults.
- `evidence/fork_live_500_and_negative_controls.log` — Foundry 1.10.1 fork test output at block 143743370 (`forge test --fork-url https://robinhood.drpc.org --fork-block-number 143743370 --match-contract FlockLiveTest -vv`): 9 passed, 0 failed.
- `evidence/fork_test_FlockLive.t.sol` — exact fork test source (independent of dossier harness; includes negative controls).
- `evidence/bridge_mempool_siblings.json` — cross-chain routes, fees/times/min/fallbacks, private mempool/PGA details, sibling table.
- `evidence/external_prices.json` — Hyperliquid allMids snapshot (HYPE/ETH) and on-chain pools prices.
- **UNVERIFIED blockers:** (1) Exact fast-bridge quote (Relay API HTTP 400, LiFi HTTP 429); canonical route confirmed via Robinhood docs and measured Ethereum gas; blocker does not affect NO-GO since gross net is already <$1 with no bridge fee. (2) Exact LP add/remove liquidity & swap slippage for $500 not fork-simulated end-to-end (modeled from 30 bps pool fees and reserves; GIGA impact estimate is order-of-magnitude; blocker: need local fork with token balances/routing); still only worsens net. (3) Root cause of dossier's vault code-hash mismatch (same bytecode size but different keccak) is unknown; live hash was independently recomputed at dossier pin, our pin and latest. (4) Exact keeper intent/ordering in same block cannot be predicted from historical logs (labeled risk, not blocker).
