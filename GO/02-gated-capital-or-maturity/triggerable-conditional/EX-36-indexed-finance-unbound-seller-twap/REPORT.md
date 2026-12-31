# EX-36 — Indexed Finance UnboundTokenSeller TWAP drain — Ethereum mainnet

**Verdict:** GO · **Category:** triggerable_conditional
**Confidence:** MEDIUM · **State checked at:** 2026-12-22T00:24:59Z (Ethereum block 26682333)
**Dossier:** `extractables/conditional/EX-36-indexed-finance-unbound-seller-twap.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The DEGEN `UnboundTokenSeller` (`0xBe54...5334`) still holds **11,209.545628035386346553 RUNE** (unchanged from dossier pin) and the 2% premium formula plus arbitrary Uniswap path can drain it after a >=20-minute permissionless oracle TWAP manipulation. However, the dossier's single-venue economics are **wrong on live state**: a SushiSwap RGT/WETH pair holds 1.7263 WETH / 261,461.8 RGT (27.25x deeper than the thin UniV2 pair 0.06334 WETH / 9,599.2 RGT), so a UniV2-only pump is immediately arbitraged (fork control: independent arb earns 0.4416 WETH and collapses TWAP from ~81x to 1.32x). I corrected the strategy to pump **both** RGT venues proportionally in one prepare tx, wait >=1,200s, drain the seller, and sell RUNE on the deeper SushiSwap RUNE/WETH pair. At live state: min viable capital **$169.29** yields **$7.21 net**; recommended within-$500 size (0.011 WETH UniV2 + scaled 0.2998 WETH Sushi) uses **$462.10 capital + ~$1.25 gas** and nets **$30.24**; tested max size (28.254 WETH capital, $42,008.77) nets **$124.13**. The trigger is permissionless but non-atomic (20-minute price hold); recommended GO is `triggerable_conditional`.

## 1. Dossier re-derivation against live state

- Protocol/contracts verified from research source and deployed code: seller proxy `0xBe54f877a0B4B85c01456af1ec95426C70925334`, implementation `0x2F0869D7AFd6638d2c83Fb2bfD79d5956D0cB952` (codehash `0x6bcb70...1396`), oracle `0xFa5a44D3Ba93D666Bf29C8804a36e725ecAc659A` (`0x1e2bf7...7351`), DEGEN pool `0x126c121f99e1E211dF2e5f8De2d96Fa36647c855`, premiumPercent=2, oracle unchanged. Chain id 1; pinned header block 26682333 timestamp 1797899099 (`2026-12-22T00:24:59Z`); latest observed block 26682673 (live).
- Bug path re-derived from deployed/source: `executeSwapTokensForExactTokens(RUNE,RGT,D,path)` computes `maxAmountIn = calcOutGivenIn(RGT,RUNE,D)` using TWAP from `oracle.computeTwoWayAveragePrice` (min 1,200s, max 2 days), checks only `path[0]==tokenIn && path[last]==tokenOut` (no intermediate whitelist), calls router `swapTokensForExactTokens`, refunds `maxAmountIn - amountIn` in RUNE to caller, and calls `_pool.gulp(RGT)`. `oracle.updatePrice` is permissionless and writes one observation per hour-window; TWAP between stored observation and current cumulative price requires the manipulated price to persist across >=1,200s. `canUpdatePrice(RUNE)=true`, `canUpdatePrice(RGT)=true`; observation range query returned empty (no recent observations); `calcOutGivenIn`/seller remain callable.
- Live state at pin: seller RUNE `11,209.545628035386346553` (identical to dossier); DEGEN pool RGT balance/record `3.570161687638963490 RGT` (dossier pin: 257.207095273416355524 RGT) — changed by third-party pool activity but `desiredDenorm=1.929e18 > 0` and record synced, so path still works. UniV2 RGT/WETH pair `0xDc2b...2f53` reserves 0.063342483545353546 WETH / 9,599.206233549784214890 RGT (unchanged). **New critical live finding:** SushiSwap RGT/WETH pair `0x18A7...Cf04` has 1.726337537274003936 WETH / 261,461.788199665250531291 RGT at same spot (~6.6e-6 WETH/RGT), and SushiSwap RUNE/WETH pair `0xcc39...e6Da` has 341,953.806 RUNE / 2.977530 WETH (vs UniV2 RUNE pair 55,306.478 RUNE / 0.480615 WETH). Dossier missed these venues.
- Fork proof at block 26682333: original single-venue path (0.5067 WETH UniV2 buy, warp +1300s) drains seller to 17,510,754 wei and nets 0.0792387 WETH on the isolated fork (dossier PoC reproduced); but adding one independent Sushi→UniV2 arbitrage trade at t0+12s (0.08 WETH -> 11,546.5 RGT -> 0.521625 WETH) earns 0.441625 WETH and drops post-arb oracle TWAP from ~81x to 1.32x fair; dossier D=179.29 RGT then buys only 183.7 RUNE (not 11,209) and max D within all 8,529 bought RGT buys only 8,740 RUNE while attacker lost ~0.44 WETH. **The dossier's single-venue profit/gate math is not defensible against live liquidity.**
- Corrected dual-venue path in actual broadcast contract: constructor wraps ETH, buys tiny RUNE, buys RGT on UniV2 with wUni and on Sushi with wSushi = wUni × sushiWethReserve / uniWethReserve (keeps prices equal), calls `updatePrice(RUNE)` and `updatePrice(RGT)` atomically; `execute(D)` after >=1200s seeds fake RUNE/FAKE/RGT pairs, calls seller to drain full RUNE stash, unwinds, sells RUNE on Sushi, sells leftover RGT pro-rata across both RGT pools, unwraps WETH to owner. Fork tests of exact contract: 4/4 pass; recommended drains seller to 77,307 wei, owner profit 0.021178554051383381 ETH.
- Difference table:

| Dossier claim | Live observation (pin 26682333 / reads 26682673) | Difference / correction |
|---|---|---|
| Single-venue UniV2 manipulation 0.5067 WETH for 81x; net ~$112.25 at $1,481.36 ETH and 0.251 gwei gas | UniV2-only manipulation is arbitraged away via deeper Sushi RGT pair (1.726 WETH/261,462 RGT); independent arb earns 0.4416 WETH, TWAP collapses to 1.32x | Dossier missed SushiSwap venue; single-venue expected profit is negative after arb. Corrected dual-venue strategy required |
| Seller RUNE 11,209.545628035386346553 | Identical at pin | Confirmed |
| DEGEN RGT pool record 257.207 RGT | 3.570 RGT | Changed by pool activity; desiredDenorm still >0; does not block |
| Oracle canUpdatePrice true; observations writable | true for both RUNE/RGT; no observations in range | Confirmed permissionless trigger; 20-min min wait still mandatory |
| RGT/WETH pair ~9,599.206 RGT/0.063342 WETH | identical | Confirmed |
| RUNE/WETH exit via `0x8d2A...c7`; net 0.07917 WETH gross; gas 13.55M/$5.04 | Deeper Sushi RUNE/WETH `0xcc39...e6Da` gives 0.094234 ETH for 11,209.55 RUNE (vs 0.080793 UniV2); exact broadcast contract gas ~14.70M for both phases; ETH $1,486.8244 at pin, gas ~0.057 gwei | Exit improved; capital/corrected P&L: min $169.29→$7.21 net, recommended $462.10→$30.24 net |
| Dossier pin 26678950; 5 WETH working capital; conditional due 20-min TWAP | Pin 26682333; minimum capital 0.113017 WETH ($168.04) for >$5 net; recommended 0.310795 WETH ($462.10) | Corrected capital sizing; timing gate remains 20 min (<24h) |
| Pictured 5 WETH "no flashloan required" | Atomic flashloan impossible for 20-min hold; capital must be held across blocks. Min size $169 <$500 | Confirmed no atomic flashloan; corrected minimum capital |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Ethereum mainnet only; ETH is treasury, funding, gas and profit asset. ETH → chain: none needed (already on Ethereum; wrap to WETH inside contract). Chain → ETH: contract unwraps WETH to native ETH and sends to owner in execute tx; no bridge, fee, wait, minimum or fallback. Starting capital = native ETH sent as `msg.value` on prepare; gas paid in ETH. No token acquisition beyond buying RGT/RUNE on two DEXs inside the prepare tx.
- Exit venue: SushiSwap router `0xd9e1...8B9F` RUNE/WETH pair offers 0.094234 ETH for the full 11,209.55 RUNE (getAmountsOut verified); leftover RGT split pro-rata UniV2/Sushi; all realized in same execute tx. Net repatriated value after bridge/swap = already-native ETH; no bridge costs.

## 3. Private mempool / front-running

- EVM: Flashbots Protect RPC `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`; exact submission command in `broadcast/README.md` (`RPC_URL=REDACTED ./run.sh prepare --broadcast`, then execute after 20 min). Builders/blocks: Flashbots Protect / MEV Blocker; bloXroute/Merkle/Titan can be used with authenticated endpoints.
- Non-atomicity: the 20-minute TWAP window cannot be in one atomic bundle (blocks advance in real time). Both txs can be submitted privately individually, but after prepare lands the elevated RGT price is public on-chain. Copycats/front-runners: another searcher could call `updatePrice` in a later hour or arb RGT venues if misaligned, or RGT holders could sell into the pumped price. Dual-venue alignment in one tx removes cross-pool arb; recommend executing at exactly T0+1200-1260s, monitoring RGT price, and using private RPC. Mitigation for external RGT inventory: smaller window and fast execute; worst case abort/recover.

## 4. Flashloan feasibility

- **Atomic flashloan: impossible.** The oracle requires observation age >=1,200s and the price must persist across blocks; no atomic transaction can hold a 20-minute TWAP. Aave V3/Balancer V2/Uniswap V3/Morpho/Euler flash loans revert if not repaid same tx/block; cannot hold RGT/WETH across 20 min. Acquisition-only flashloan (borrow WETH, buy RGT, hold) is impossible without repayment; LP/receipt/PT token flashloan same atomic constraint.
- **Collateralized loop:** no verified liquid lending market for RGT or Uniswap/Sushi RGT LP as collateral with 20-min WETH borrowing; Aave/Morpho RGT markets not found; would require manual vault borrow and still 20-min market/price risk; not beneficial for a $462 max-size trade. **Non-atomic best funding:** own capital in WETH/ETH held across the window (~0.311 WETH recommended, 0.113 WETH min); no fee. Marked `flashloan_feasible=false`, fee $0.

## 5. Minimum capital and loopability

- All-in minimum: principal wUni 0.004 WETH + scaled wSushi 0.109016 WETH + RUNE seed 0.000001 WETH = **0.113017 WETH = $168.04**; gas both phases ~14.70M × 0.0572 gwei = 0.000840 ETH = **$1.25**; all-in **$169.29**; fits $500 budget (shortfall $0). Expected net at min size **$7.21** (gross $8.46 − gas $1.25). Recommended size: total capital 0.310795 WETH = **$462.10** + gas $1.25 = **$463.35** all-in; net **$30.24**. Gas sensitivity is material: break-even is ~1.44 gwei at recommended size (gross 0.02118 ETH / 14.70M gas) and ~0.39 gwei at min size; at pin gas 0.0572 gwei gas costs $1.25, at >1.44 gwei recommended size turns net-negative.
- Loopability: **not loopable on the same stash** — one execute drains seller to 77,307 wei; all 11,209.5456 RUNE are paid out. Other 6 Indexed sellers have no meaningful RUNE/value (recon: other sellers only dust/minimal tokens); one-shot. Decay/stop: stop after execute; cannot repeat unless new unbound tokens arrive at seller in future. Binding constraint: 20-min TWAP persistence + gas price (break-even 1.44 gwei at recommended size, 0.39 gwei at min size) + external RGT seller risk.

## 6. Maximum profit and siblings

- Optimized sizes tested with exact broadcast contract: wUni 0.004 → capital $168.04, gross $8.46, net $7.21; 0.011 → capital $462.10, gross $31.49, net $30.24; 0.5 → grid gross ~0.08345 WETH; **1.0 WETH wUni** → total capital 28.254025 WETH = $42,008.77, gross 0.084328156971461596 ETH = $125.38, gas $1.25, **net $124.13**; 2.0 → slightly lower 0.084266 WETH gross. Liquidity cap is the two RGT pools (total RGT locked ~271k; buying >1 WETH UniV2 approaches price limits and rising capital); RUNE exit capped by Sushi RUNE pair depth ~342k RUNE/2.98 WETH yielding 0.094234 ETH for all stash. Arithmetic: gross = RUNE sale 0.094234 ETH − fair cost of D RGT delivered (≈0.09745/F) − swap fees/slippage; at 1.0 wUni gross 0.084328 ETH.
- Sibling table:

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| DEGEN UnboundTokenSeller | Ethereum | 0xBe54...5334 | 11,209.5456 RUNE (~$145 fair; Sushi sale 0.0942 ETH) | min $21 net? max $124.13 net (tested) | LIVE, fork-proven | `evidence/fork_tests.log` |
| Other 6 Indexed UnboundTokenSellers | Ethereum | 0xe487...e148, 0xd7bc...f3a0, 0x3b08...929, 0xc6ee...eef6, 0x9d8f...6c38, 0x7fbb...adad | recon balances no meaningful RUNE/value; most txs=0 | ~$0 | No actionable stash | `recon/ndx_seller_balances.json` |
| SushiSwap RGT/WETH & RUNE/WETH | Ethereum | 0x18A7...Cf04 / 0xcc39...e6Da | 1.7263 WETH/261,461.8 RGT; 2.97753 WETH/341,953.8 RUNE | N/A (venue; arbitrage risk; exit depth) | Live; critical correction | `evidence/raw_reads.json`, `test_singleVenue_arbNegativeControl` |
| UniV2 RGT/RUNE pairs | Ethereum | 0xDc2b...2f53 / 0x8d2A...4c7 | 0.06334 WETH/9,599.2 RGT; 0.480615 WETH/55,306.5 RUNE | N/A (oracle source; thinner exit) | Live | `evidence/raw_reads.json` |
| Cross-chain Indexed | — | none | — | $0 | No protocol deployment outside Ethereum | research lineage |
| Duplicate/overlap check | — | other EX dossiers | — | No other EX targets Indexed UnboundTokenSeller/oracle | Distinct | `extractables/`/`pocs/INDEX.csv` scan |

## 7. Timing, locks and maturity

- Gate: oracle observation must be >=1,200s old and <=172,800s old at execute. `canUpdatePrice` is true now; no privileged role, no scheduled print/victim/keeper. Not atomic: prepare tx records observation at T0; execute at T0+1200s..T0+172800s. To be first: write observation immediately after atomic dual-pool buy in one prepare tx; wait near minimum 1,200-1,260s; execute privately. If someone else trades RGT during window, TWAP dilutes → monitor and abort/recover.
- Lock >24h: none. Maturity_days 0.0139 (20 min, non-lock market position). Ways to shorten below 1,200s: none — oracle `SHORT_TWAP_MIN_TIME_ELAPSED=1200` hard-coded; cannot manufacture observation timestamp; no secondary market/early-exit for TWAP.
- Dated calendar (2026-12-22 UTC): T0 (~now, e.g., 01:15Z) prepare tx with 0.011 WETH scale; T0+1,200s (~01:35Z) execute tx (must beat T0+172,800s = 2026-12-24 ~01:15Z); same tx unwinds to ETH; T0+1,210s exit/repatriation complete (native ETH); no bridge. If missed/expired: call `recover()`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: seller lock/oracle revert, calc amount, FakeToken pair edge, gas out | L | M | Fork tests exact contract at min/rec/max sizes; 1.05×D seed bound; timing checks; `recover()` | Low; execution reverts atomically |
| Market: RGT price collapse from external holders (12.48M supply vs 271k in pools) during 20-min hold; RGT inventory selling into pumped price | M | H | Pump both venues in one tx; hold only 1,200s; monitor oracle/price; abort/recover; size within budget | High residual for larger size; worst case loses capital (up to $462 recommended, $42k max) |
| Execution: gas spike; break-even ~1.44 gwei at recommended (14.70M gas), ~0.39 gwei at min | M | H | Check `cast gas-price`; execute only at low gas; recommended net $30.24 at 0.057 gwei; skip if gas > ~1 gwei | Gas spike can flip ROI negative; abort/recover if not yet prepared |
| MEV/front-run: copycat observes prepare, pokes oracle/price, arb if pools misaligned; sandwich settle | M | M | Atomic dual-pool alignment; private Flashbots/MEV Blocker; tight 1200s; min-out guard improvement suggested (current 0) | External RGT holders/copycats can dilute TWAP |
| Bridge: none (Ethereum only); no wrapped-asset/bridge risk | L | L | No bridge; native ETH | None |
| Regulatory/legal: oracle manipulation / extracting stranded seller funds; securities/tax | M | M | Treat as unauthorized market manipulation; legal review; private tx | Regulatory risk could dominate for institutional actor |
| Counterparty: seller controller/owner pause? seller has only `_lock_`; controller can set premium? premiumPercent=2 live; no pause; oracle owner? oracle immutable/observations permissionless | L | L | Re-read live state before prepare; controller is governance but no pause path observed | Controller could change premium (2→?) in theory; not observed; check before tx |

- Worst-case loss including gas: at recommended size, full manipulation capital 0.3108 WETH (~$462) can be impaired if RGT price collapses/external sell (plus $1.25 gas); at max size $42,009 + gas. Do not risk >$500 for the base GO; recommended fits budget; min size limits worst case to ~$169.

## 9. Execution package

- Files/roles in `broadcast/`: `run.sh` (chain-id 1, preflight, oracle canUpdate, balance/capital check, TWAP elapsed check, dry-run default, `CONFIRM_BROADCAST=YES` gate), `src/IndexedFinanceTwapAttack.sol` (constructor prepare with dual-pool scaling + exact reserve math + oracle observations; owner-only `execute(D)` with 1200s/172800s checks, 1.05×D seed, fake pairs, seller call, Sushi RUNE exit, pro-rata RGT exit, unwrap ETH; `recover()`), `script/IndexedFinanceTwap.s.sol` (prepare/execute phases, off-chain D binary search), tests (3 files), unsigned tx JSONs (`prepare`, `execute`), `foundry.toml`, vendored `lib/forge-std/`.
- Exact commands/env names: `broadcast/README.md`; no keys/URLs in files. Preflight/expected output/abort conditions documented; `evidence/dry_run.log` shows prepare simulation `ATTACKER_CONTRACT ...`, `wUni 11000000000000000`, `wSushi 299794258878676750`, `totalCapital 310795258878676750`.
- Simulation/fork evidence: `evidence/fork_tests.log` (12 tests pass: 5 original, 2 dual venue, 4 contract, plus negative controls), `evidence/calculations.json`, `evidence/raw_reads.json`.
- Private mempool command: set `RPC_URL=REDACTED`; `./run.sh prepare --broadcast` then `./run.sh execute --broadcast` after 20 min. Rollback/exit: if execute fails/reverts, call `recover()` (owner-only) to withdraw all RGT/RUNE/WETH/ETH; if prepare missed 2-day window, `recover()`.

## 10. Verdict and reasoning

- **GO — `triggerable_conditional`.** Live seller RUNE stash unchanged and permissionless trigger verified; corrected dual-venue strategy is fork-proven on exact broadcast contract. Exact numbers: min all-in capital **$169.29** → net **$7.21**; recommended all-in **$463.35** → expected net **$30.24**; tested max **$124.13** at $42,008.77 capital (capital-gated for max, but executable within $500 at recommended/min). 20-minute TWAP gate is permissionless and self-manufactured (`canUpdatePrice=true` now), <24h, no lock; vaporware dossier single-venue economics are corrected: Sushi RGT liquidity enables immediate arb, so dual-pool pump is required. Dossier claimed $112 net at $5 WETH supply with single-venue UniV2 manipulation; actual live diagnosis: single-venue is arbitraged (arb earns $656 in fork), dual-venue recommended net $30.24 at $463 capital, and max net $124.13 needs $42k. Gas sensitivity is material (break-even ~1.44 gwei at recommended). What flips to NO-GO: gas price sustained >~1.4 gwei (recommended) or >~0.39 gwei (min), external RGT seller/MEV collapses TWAP price before execute, seller balance emptied by another actor, or legal/compliance block on oracle manipulation.
- Residual caveats: raw reads at latest provider block where 26682333 state pruned; frozen timestamp fork tests; 20-min live persistence UNVERIFIED; max size untested beyond 2.0 wUni (2.0 slightly lower). Confidence MEDIUM.

## 11. Evidence index

- `evidence/pinned_block.json` — raw block 26682333 header (ts 1797899099).
- `evidence/chain_liveness.json` — latest block/gas/basefee.
- `evidence/raw_reads.json` — seller balance/premium/oracle, DEGEN record, Uni/Sushi RGT & RUNE reserves, canUpdatePrice, codehashes.
- `evidence/source_and_code.json` — source hashes/critical code excerpts for seller impl/oracle.
- `evidence/calculations.json` — P&L for min/rec/max/size2, dual-venue vs single-venue correction, gas math.
- `evidence/negative_controls_and_checks.md` — TWAP/fair-price/arb negative controls, sibling sellers, oracle checks.
- `evidence/liquidity_exit.md` — Sushi/Uni venues, timing/calendar, private mempool, bridge (none).
- `evidence/fork_tests.log` — 12/12 forge tests pass at block 26682333.
- `evidence/dry_run.log` — prepare dry-run output.
- `evidence/unverified.md` — 20-min live persistence, gas, slippage, other sellers, read block, max >1 size.
