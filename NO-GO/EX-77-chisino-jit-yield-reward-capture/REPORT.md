# EX-77 — Chisino pUSD JIT yield reward capture — MegaETH mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:20:29Z / MegaETH block **35,105,418** (live head 35,106,662 at 01:41:12Z)
**Dossier:** `extractables/conditional/EX-77-chisino-jit-yield-reward-capture.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and still live in the exact deployed bytecode: `ScratchGame.play()` triggers `pUSD.harvest()` and 50/50 split + `FeeDistributor.notifyDistribution()`, and a same-transaction deposit of USDm→pUSD owns the notified reward share because distribution uses current `eligibleSupply`. Historical positive control at block 33,181,738 with a real Aave V3 USDm flashloan of 20,460 USDm reproduced **+129.891530390103736434 USDm** net profit.
- At live pin block **35,105,418** (2026-12-22T01:20:29Z), `pendingYieldAssets = 3.470049175554214017 pUSD`, `eligibleSupply = 1,575.331611187781722905 pUSD`, `lastHarvest = 1,795,978,750` (cooldown 3,600s elapsed since 2025-11-29). Code hashes, owner/yieldRecipient/rewarder, paused/migration flags are unchanged from the dossier pin 35,090,000; pending yield grew only by 0.027988 pUSD in 15,418s (measured 0.15683908 pUSD/day linear).
- **Expected net now = -$2.58** for the best feasible $500-budget own-capital route (exact -2.58403365 pUSD); optimal Aave flashloan (X=765.41 USDm) nets **-2.81704 pUSD** before gas (guard simulation at block 35,106,516: X=766.08 USDm → -2.81672 pUSD); unbounded own capital still loses **-1.26534 pUSD** asymptote. **Max positive extractable now = $0.**
- **Decisive blocker:** live pending yield is 4.0× below the flashloan break-even **13.732339 pUSD** and 7.2× below the $500-budget direct-capital break-even **25.026417 pUSD**. At the measured accrual rate, flashloan break-even is **~65.43 days** away (2027-02-25T11:42:31Z) and **$5 net** is ~154.02 days away (2027-05-25T01:56:13Z). There is no permissionless way to manufacture the yield accrual, and no capital is locked, so at today's state no positive category fits → **NO-GO `no_go`**.
- **Flashloan:** feasible mechanically via Aave V3 MegaETH USDm pool `0x7e324AbC...` (5 bps; 2,447,608.75 USDm liquidity), but unnecessary/negative now; atomic only; no leaf-level funding problem.

## 1. Dossier re-derivation against live state

**Protocol / chain / addresses (all verified live at block 35,105,418 unless noted):**

| Role | Address | Live verification |
|---|---|---|
| pUSD receipt token (StableYieldWrapper) | `0x4fd02a1A80923cE1D7E70A8719421431Ea286941` | code size 10,744; codehash `0xa2d0beb9416362a88ab1e42dc2a62ac5f6348650788737457ff4ea414a474be8` (matches dossier); verified source saved `evidence/pUSD_verified_source.sol`; totalSupply 7,679.860129591973891441; eligibleSupply 1,575.331611187781722905; pendingYieldAssets 3.470049175554214017; totalManagedAssets 7,683.330178767528105458; paused=false; migrationPending=false |
| Aave yield adapter (current) | `0x99B09549CA6e0F082E449D341111290e50F5cdB2` | code size 4,949; codehash `0x062c8459...a6c85`; asset = USDm; wrapper = pUSD; aToken balance 7,683.330178767528105458 aMegUSDm |
| YieldController / GameRewardsController | `0xe44ea66B1e1B60aeCb892384C632f407558f21AD` | code size 6,687; codehash `0x8dced697...ff6397`; pUSD.yieldRecipient |
| ScratchGame | `0xe237cbd7a4A758250b0906EBf2BaBa8CDd88B7C6` | code size 11,946; codehash `0xd5499df2...c2677`; lastHarvest 1,795,978,750; harvestCooldown 3,600; pendingRequestCount 16; nextRequestId 2,121 |
| FeeDistributor / Rewarder | `0x30995ba1eFfEFd23d29d8D97410A0d4be080657b` | code size 4,593; codehash `0xcc7d96d8...23559`; pUSD balance 16.524793652552483661; rewardPerTokenStored 8,717,128,784,473,776; earned(Safe) 0.8996779488 pUSD |
| Aave V3 Pool (MegaETH) | `0x7e324AbC5De01d112AfC03a584966ff199741C28` | code size 1,841; codehash `0xd71f8762...c0fc`; FLASHLOAN_PREMIUM_TOTAL = 5 (0.05%) |
| USDm (MegaUSD, 18 dp) | `0xFAfDdbb3FC7688494971a79cc65DCa3EF82079E7` | totalSupply 17,358,464.835722490970107006; aToken `0x5dF8...9500` holds 2,447,608.754902515265944208 USDm |
| TicketClaimVault / ScratchPrizePool / FeePool | `0x0C233682...1589` / `0xbc8582...888a` / `0xB332b6D3...4Bf0c` | pUSD balances 6,042.5267 / 1.3154 / 0; all excluded from eligibleSupply except Safe; ticket value 1.543 pUSD < 3.0 maturity so tickets are not redeemable at par |
| Safe owner (2/5) | `0x7ACFFA20dc59b17aDa1fb90952dD3Ae361E32726` | not excluded; receives 0.25 pUSD per play |

**Exact bug path in deployed code (reproduced on fork at block 35,105,418):**
1. `pUSD.deposit(X)` pulls USDm, calls adapter deposit, mints X pUSD to attacker; `eligibleSupply` increases by X.
2. `ScratchGame.play()` transfers 3 pUSD from attacker to Vault (1.5, excluded), PrizePool (1.25, excluded), Safe (0.25, eligible), mints 1 ticket, then calls controller harvest/distribution. Attacker pUSD balance becomes X−3; distribution eligible supply is `E + X − 2.75` (A = E + 0.25 + Z with Z=X−3).
3. Controller `pUSD.harvest()` mints pending yield Y to controller (excluded), splits per historical exact ratio: vault `0.4998938815990565086·Y` (excluded), FeePool→rewarder `0.4998938815990565086·Y` (excluded), prize `0.0002122368·Y` (excluded). `FeeDistributor.notifyDistribution(P)` raises `rewardPerTokenStored` by `P / eligibleSupply` using current eligible supply; `pUSD._update` hook settles balances but imposes no snapshot/min-hold.
4. Attacker's `earned = P·Z/(A+Z)`; `claim(attacker)` transfers pUSD; `withdraw` burns pUSD 1:1 to USDm; Aave repayment pulls `X + 0.0005X`. Net = `P·Z/(A+Z) − 3 − 0.0005X`.
5. Trigger is fully permissionless: anyone can call `play()` once `lastHarvest + 3600 <= block.timestamp` (elapsed 1,923,679s at pin), paying 3 pUSD. No role, oracle, signature or victim is needed.

**Live state read (raw calls in `evidence/rpc_reads_live.json`, pinned block 35,105,418):**

```
eth_call pUSD.pendingYieldAssets() @ 0x217aa8a
  -> 0x000000000000000000000000000000000000000000000000302817570e0bc881 = 3.470049175554214017e18
eth_call pUSD.eligibleSupply() @ 0x217aa8a
  -> 0x000000000000000000000000000000000000000000000055661e29e923826319 = 1575.331611187781722905e18
eth_call game.lastHarvest() @ 0x217aa8a
  -> 0x...6b0c75fe = 1795978750 ; harvestCooldown() -> 3600
eth_call aave.FLASHLOAN_PREMIUM_TOTAL() @ 0x217aa8a -> 5
eth_call USDm.balanceOf(aToken) @ 0x217aa8a -> 2447608754902515265944208
```

Fork tests (`evidence/fork_test.log`, all PASS) prove independent negative controls:
- deposit+withdraw without `play()`: 0 reward, round-trip loss 0 USDm;
- `play()` without JIT deposit: earned 0, loses 3 pUSD ticket (1 ticket minted);
- current JIT with 500 USDm: earned 0.415878128643674053 pUSD, net **−2.584121871356325947 USDm** (ticket 3) — matches model −2.58403365;
- current 762 USDm real Aave flashloan attempt reverts on repayment (dead borrower USDm = 0);
- future `vm.warp` confirms linear accrual and at +90 days (17.585566 pUSD pending) 3,700 USDm flashloan yields +1.312660 pUSD net; historical block 33,181,738 real Aave flashloan net +129.891530 USDm reproduced exactly.

**Difference table — dossier vs live:**

| Dossier claim (pin 35,090,000) | Live observation (pin 35,105,418, head 35,106,662) | Difference |
|---|---|---|
| pendingYieldAssets 3.442061388650021666 pUSD; eligibleSupply 1,575.331611 pUSD; totalManagedAssets 7,683.302190980624 | pending 3.470049175554214017; eligible 1,575.331611187781722905; managed 7,683.330178767528105458 | +0.027987787 pUSD yield accrued over 15,418s; supply/eligible unchanged; no harvest/play occurred (lastHarvest still 1,795,978,750) |
| code hashes pUSD `a2d0beb9...`, adapter `062c8459...`, controller `8dced697...`, game `d5499df2...`, rewarder `cc7d96d8...` | identical hashes at pin and live | unchanged; no upgrade |
| paused=false, migrationPending=false, owner/rewarder/yieldRecipient unchanged | true/false, same addresses | unchanged |
| ticket price 3 pUSD (1.5 vault/1.25 prize/0.25 Safe); ticket value 1.54 < 3.0 maturity | fork-observed exact deltas: vault +3.234288 (1.5 ticket + 1.734288 yield), prize +1.251472 (1.25 ticket + 0.001472 yield), Safe 0.25 eligible, rewarder notify P=1.734656 | consistent; harvest split k=0.499893881599056509 from historical exact trace |
| "own capital break-even Y≈6.0 (~16 days)" | true only for unbounded capital (asymptote); with $500 budget X=500 break-even Y=25.026417 (~137.4 days, 2027-05-08T11:57:48Z) | dossier understated budget-constrained direct-capital gate |
| flashloan break-even Y≈13.7 (~66 days) | 13.732339 pUSD = 65.43 days (2027-02-25T11:42:31Z) at measured 0.15683908 pUSD/day | confirms dossier ~66 days; exact re-derived |
| historical proof net 129.891530 USDm at block 33,181,738 | reproduced exact +129.891530390103736434 USDm with real Aave flashloan, pending-before 308.323447508373176992 | exact |
| current direct 754 USDm net −2.4447 | current 500 USDm net −2.5841; optimal flashloan X=765.41 net −2.8170; unlimited own-capital asymptote −1.2653 | live still loss at every size |

**Still live / reachable?** Yes: same deployed code, perpetual pUSD deposit/withdraw, harvest cooldown elapsed, pending yield still accrues. The path is blocked economically, not technically. No pause, no migration, no rewarder role gate on `claim`, no prior exploitation observed (lastHarvest unchanged since 2025-11-29).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → MegaETH (gas token + capital):** canonical MegaETH OP Stack Standard Bridge `L1StandardBridge = 0x0CA3A2FBC3D770b578223FBB6b062fa875a2eE75` on Ethereum mainnet (chain 1); send native ETH directly or `depositETH(uint32,bytes)`; same ETH minus L1 gas credited to sender on MegaETH in **~1–2 minutes** per MegaETH docs (one L1 block finality + sequencer relay), no protocol minimum (practical minimum driven by L1 gas, ~$0.01–0.10 at current gas). Fee: L1 gas only + optional L2 gas parameter. Risk: canonical bridge/sequencer dependency, L1 congestion, wrong-address error. Fallbacks: Rabbithole (`rabbithole.megaeth.com/bridge`, LI.FI/Aori intent swaps), Across, Stargate (LayerZero USDT0/USDm), deBridge, Portal/Wormhole, Relay; live third-party quotes **UNVERIFIED** (LI.FI public API returned HTTP 429 at check; step.exchange editorial quotes ~30 min in / seconds out with ~0.1–0.7% fees). Gas token on MegaETH is native **ETH**; acquiring it is the same canonical ETH deposit.
- **USDm acquisition (if using own capital):** official Rabbithole USDm Bridge converts **USDC → USDm at 1:1** per MegaETH docs; fallbacks LI.FI/Aori or MegaETH DEX swap from ETH/USDC. USDm = MegaUSD `0xFAfD...79E7`, 18 decimals, $1 target, 2,447,608.75 USDm in Aave aToken. Reverse USDm→USDC 1:1 is **UNVERIFIED**; DEX depth was not directly enumerated. The flashloan route needs **no USDm principal** (only gas ETH); its 3 pUSD ticket cost is paid from borrowed USDm→pUSD proceeds.
- **MegaETH → ETH (repatriation of USDm profit):** canonical L2 Standard Bridge `0x4200000000000000000000000000000000000010` → prove/finalize on L1 after OP Stack challenge period (**7-day nominal**; third-party reports cite an additional ~3.5-day execution delay); fee L2 + L1 prove/finalize gas; minimum none; failure modes challenge delay, L1 gas, bridge contract/sequencer. Fast fallbacks: LI.FI/Aori via Rabbithole, Relay, deBridge, Across (seconds–minutes, fee varies; quotes **UNVERIFIED**). Swap profit USDm→USDC/ETH via Rabbithole/LI.FI/DEX before bridging; fallback hold USDm/USDC on MegaETH. Net repatriated value after all bridge/swap costs is unknown until quotes are live (UNVERIFIED); at current state there is **no profit to repatriate** (attack net negative), so this uncertainty does not change the NO-GO. Gas/attack gas on MegaETH is negligible: historical test used 1,782,927 gas at 0.001 gwei basefee = 0.00000178 ETH (~$0.003).

## 3. Private mempool / front-running

- **MegaETH is an EVM OP Stack L2 with a single centralized sequencer and no public mempool** (transactions arrive at RPC endpoints, are forwarded to the sequencer's private mempool, and are ordered by the sequencer; docs describe ~10 ms mini-blocks and EVM blocks ~1 s). There is **no documented Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan-style private endpoint** for MegaETH; submission is directly to the official RPC `https://mainnet.megaeth.com/rpc` (or a low-latency provider/own replica/full node that forwards to the sequencer). The sequencer and RPC operator see pending transactions; no private bundle guarantee.
- **Mitigation:** single atomic flashloan transaction (deposit→play→claim→withdraw→repay all in one tx, so no interleaving within the attack); preflight re-read of `pendingYieldAssets`/guard in the same run; direct low-latency RPC; minimal advance notice/public disclosure. Copycat race: any player/competitor observing public state can call `play()` themselves when pending yield crosses threshold, harvesting the window and resetting `lastHarvest`; the pending window has been untouched since 2025-11-29 but this is not guaranteed. The sequencer could reorder/censor or a competing searcher with lower latency could win the `play()` transaction; there is no private-mempool protection to remove that risk. At current state there is no profit to steal, so front-running risk is not the binding blocker.

## 4. Flashloan feasibility

Hypotheses tested/proven on MegaETH forks (`evidence/fork_test.log`):

| Hypothesis | Provider / asset / amount | Fee / repayment | Result |
|---|---|---|---|
| Atomic flashloan of USDm (main) | Aave V3 Pool `0x7e324AbC...`, USDm `0xFAfD...79E7`; `flashLoanSimple`; aToken liquidity 2,447,608.75 USDm | `FLASHLOAN_PREMIUM_TOTAL=5` = 0.05%; e.g. 20,460 USDm → 10.23 USDm fee historical; optimum now X=765.41 → 0.3827 USDm fee | Mechanically works; historical +129.891530 USDm reproduced; **live optimal net −2.81704 USDm**, and 762 USDm current flashloan reverts on repayment (shortfall). Feasible but negative now. |
| Acquisition-only | Flash borrow USDm to fund deposit; same as main | same 5 bps | Equivalent to atomic main; no separate capital need beyond gas. |
| LP/receipt/PT token flashloan | No verified pUSD/USDm LP or lending market with pUSD liquidity; pUSD is non-rebasing receipt; even borrowing 100% of eligible supply (1,575.33 pUSD) cannot capture more than P=1.734656 pUSD at current Y < 3 pUSD ticket | N/A (no provider found; would need external pUSD pool) | Not viable/irrelevant; no pUSD flash venue observed; cannot bypass ticket cost at current Y. |
| Flashloan + collateralized loop | USDC/USDm borrowed as collateral? pUSD deposit is 1:1 and non-lending; no yield-bearing collateral loop | 5 bps + swap fees | Not applicable; deposit/withdraw 1:1 lossless except 3 pUSD ticket, so no loop leverage; larger X only approaches P. |
| Non-atomic substitute | Own capital USDm + gas | no flash fee; opportunity cost only | Current best within $500 (X=500): net **−2.584 pUSD**; unlimited capital asymptote **−1.265 pUSD**; also negative. |

**Verdict:** Aave V3 MegaETH USDm atomic flashloan is **feasible** (provider/asset/liquidity verified live; exact historical proof fork-executed; fee 5 bps) but **unnecessary at current state because every size is loss-making**; at future break-even it is the lowest-capital route (gas/bridge only). No non-atomic impossibility: the attack is naturally atomic at maturity.

## 5. Minimum capital and loopability

- **All-in minimum capital (at a future viable threshold, flashloan route):** principal 0 (Aave supplies USDm inside tx); flashloan fee 0.05% is deducted from loan proceeds and covered when net >0; ticket 3 pUSD paid from borrowed USDm→pUSD receipts; gas on MegaETH ~0.0000018 ETH (~$0.003); bridge ETH cost ~$0.01–0.10 L1 gas + small ETH on MegaETH (say $0.50–2.00 including buffer). **Minimum ≈ $2.0**, well within the **$500** budget ($498 spare). At current state, if one forced an attack, the attacker must fund the negative net (~$2.82 for optimal flashloan or $2.58 for $500 direct) plus gas/bridge; the guard aborts before broadcast.
- **Direct-capital alternative:** X=500 USDm all-in ~$500 + gas/bridge; current net −2.584 pUSD; $500-budget break-even requires Y=25.026417 pUSD (~137.4 days, 2027-05-08T11:57:48Z). Unbounded own-capital break-even Y=6.001274 (~16.14 days, 2027-01-07T04:40:38Z) is asymptotic only and needs arbitrarily large X (no levered loop); not the practical route.
- **Fits $500?** Yes (flashloan gas-only route), but only once yield clears break-even; **today it is negative by $2.58–$2.82**.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Binding constraint: pending yield Y is a single harvest bucket; `play()` calls `harvest()` and sets `pendingYieldAssets≈0` / `lastHarvest=block.timestamp`, with cooldown 3,600s; each new loop must wait for new Aave yield accrual (weeks/months at measured 0.15683908 pUSD/day). Profit per loop at live Y is negative; decay/stop condition: stop if `pendingYieldAssets < 13.732339 pUSD` (flashloan break-even) or if `expectedNet < MIN_NET_USDM`; cumulative profit across K loops is sum of independent harvest buckets, not compounding capital (no principal lock).

## 6. Maximum profit and siblings

- **Live-liquidity-capped max at pin:** zero positive extraction. At Y=3.470049, P=1.734656; best flashloan net −2.81704 pUSD at X=765.41; best $500 own-capital net −2.58403 pUSD; best unbounded own-capital asymptote −1.26534 pUSD. `max_profit_usd = 0` (no positive size; do nothing is optimal).
- **Projected future values (linear measured accrual 0.15683908 pUSD/day; UNVERIFIED persistence):**

| Horizon from pin | Pending Y (pUSD) | Optimal flash X (USDm) | Expected net (pUSD) |
|---|---:|---:|---:|
| day 0 (pin) | 3.4700 | 765.4 | −2.817 |
| day 16 | 5.9795 | 1,496.5 | −2.294 |
| day 66 | 13.8214 | 3,093.5 | +0.0295 |
| day 90 | 17.5856 | 3,690.7 | +1.3140 |
| day 155 | 27.7801 | 5,042.6 | +5.058 |
| day 297 | 50.0513 | 7,306.8 | +13.927 |

- **Sibling table (same protocol / other surfaces and cross-chain):**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Chisino historical harvest window | MegaETH | pUSD `0x4fd0...` / Game `0xe237...` | 7,819.98 USDm managed; pending 308.323 pUSD | +129.89 USDm historical | historical proof at block 33,181,738, already spent/harvested; not live | `evidence/fork_test.log` |
| Chisino current pending yield (target) | MegaETH | same | pending 3.470 pUSD; eligible 1,575.33 pUSD | 0 (max); −2.82 to −1.27 pUSD if attempted | live but negative; gate ~65.4d to break-even | `evidence/calculations.json` |
| Chisino StakingManager v2 / HOUSE | MegaETH | `0xAE804797...f559` / `0xC1D160...7352` | totalStaked 0; 100M HOUSE all in Safe (excluded); 44.037 pUSD epoch dividends stranded | 0 | no permissionless reward path; not part of JIT | dossier state + live reads |
| TicketClaimVault | MegaETH | `0x0C233682...1589` | 6,042.53 pUSD backing 3,919 tickets; ticket value 1.543 < 3.0 maturity | 0 (not mature) | no unprivileged redeem; marketplace listing is secondary transfer | live reads + dossier traces |
| ChisinoProtocol v2/v1 & PrizePool | MegaETH | `0xed0A...` / `0x13Bd...` / `0xbc85...` | 285.58 / 45.31 / 1.315 pUSD protocol/prize balances | 0 | no GAME_ROLE holders at dossier pin; role-gated/admin paths not attacker | live balance reads + dossier |
| Other Chisino deployments / chains | — | 51 deployer contracts across 43 code clusters; no other chains | — | 0 | deployer lineage checked in dossier; no factory/cross-chain duplicate or separate EX dossier found | `pocs/INDEX.csv`, dossier addresses |
| Duplicate/overlap check | — | EX-42 Arrowfarm, EX-47 Flock Manager, EX-25 Atrium are other JIT patterns; no pUSD/Chisino EX | — | — | not duplicates (different protocols/chains) | grep across `extractables/` and `pocs/INDEX.csv` |

- **What caps total:** current pending yield is the only feePool source; max extractable approaches `0.49989388·Y − 3` (minus flash fee) as X grows, so total profit is bounded by yield accrual rate × time, not by attacker capital or Aave liquidity (2.447M USDm far above optimal ~0.8k now, ~7k at day 297). Exit liquidity of USDm is ample relative to amounts at stake ($1 stable; Aave 2.45M), though direct DEX/bridge quotes are UNVERIFIED.

## 7. Timing, locks and maturity

- **Gate:** `ScratchGame.play()` harvest gate is already open (`lastHarvest=1,795,978,750`, cooldown 3,600, timestamp 1,797,902,429 => 1,923,679s elapsed). The permissionless trigger (`play()`) can be included in the same atomic flashloan tx. **The real gate is yield accrual**: `pendingYieldAssets` must grow from 3.470049 to ≥13.732339 pUSD for flashloan break-even, requiring ~65.43 days at measured 0.15683908 pUSD/day; ≥27.627160 pUSD for $5 net (~154.02 days); ≥25.026417 pUSD for $500-budget direct capital (~137.44 days). **No way to manufacture yield permissionlessly** (can only call `harvest()`/`play()` which harvests and resets pending to ~0; cannot donate yield to adapter/Aave index; cannot shorten cooldown/accrual).
- **Locks >24h:** no capital lock in the flashloan route (capital only deployed inside the trigger tx); waiting is opportunity time, not locked funds; hence not `maturity_gated`. Direct-capital route would lock X only momentarily within the trigger tx if executed atomically after threshold.
- **Best execution window:** monitor `pendingYieldAssets` and `lastHarvest`; act atomically in one tx immediately after threshold is crossed and before any player calls `play()`; re-check guard in preflight. If a different `play()` lands first, the bucket resets to ~0 and the wait restarts.

**Dated calendar (projected from live pin, current linear accrual):**

| Date/time (UTC) | Event |
|---|---|
| 2026-12-22T01:20:29Z | Live pin block 35,105,418; pending 3.470049 pUSD; **NO-GO now** (expected net −2.58 to −2.82 pUSD) |
| 2027-01-07T04:40:38Z | +16.14d: unbounded own-capital asymptotic break-even Y=6.001274 (not practical for $500 budget) |
| 2027-02-25T11:42:31Z | +65.43d: flashloan break-even Y=13.732339 (net ~$0; first possible viable atomic flashloan if no play harvested) |
| 2027-05-08T11:57:48Z | +137.44d: $500 direct-capital break-even Y=25.026417 |
| 2027-05-25T01:56:13Z | +154.02d: flashloan net ≥ $5 (Y=27.627160; optimal X≈5,043 USDm) |
| 2027-08-14T10:44:46Z | +235.39d: flashloan net ≥ $10 (Y=40.388692) |
| After gate | T0 atomic: Aave flashLoanSimple USDm → pUSD.deposit → approve game 3 → play() → rewarder.claim → pUSD.withdraw → approve/repay Aave in one tx; then swap/bridge USDm to ETH treasury (fast bridged via LI.FI/Aori/Rabbithole or canonical 7d, quotes UNVERIFIED); abort if guard/ticket/rewarder state changed. |

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: pUSD/controller/game/rewarder upgrade, pause, adapter migration, exclusion/rewarder changes, reentrancy | L | H | Codehash + paused/migration/excluded/owner/rewarder checks in script preflight; revert on mismatch; run dry-run before broadcast | Admin Safe 2/5 can upgrade/pause; active state currently clean |
| Smart contract: hidden guard in deployed game/controller not obvious | L | M | Fork executions at live/historical pins + negative controls all matched; exact source for pUSD verified; historical real flashloan reproduced | Controller/game source unverified (only decomp/trace); codehash pinned |
| Market: yield accrual slows/stops, Aave market changes, USDm depeg | M | M | Recompute live pendingYieldAssets/thresholds immediately before execution; abort if below guard; USDm is $1 stablecoin (UNVERIFIED bank/issuer risk) | Future rate assumed constant in projections; current negative state is exact |
| Market/competition: another player calls play(), harvesting pending yield and resetting bucket | M | H | Single atomic tx; monitor pending yield/lastHarvest; low-latency direct RPC; abort if lastHarvest changed | One-shot race in a single-sequencer chain; cannot fully prevent |
| Execution: gas/RPC/nonce/key handling, failed tx, wrong chain, bridge failure | L | M | Chain-id 4326 + codehash preflight; env-only key; dry-run default; gas negligible; bridge canonical/fallbacks | MegaETH public RPC occasional 403 from scripted clients without UA; use robust RPC; bridge third-party quote UNVERIFIED |
| MEV/front-running: sequencer sees pending tx, copycat/sequencer reorder or censor | M | H | Atomic single tx; no public mempool (MegaETH sequencer-private); direct official RPC; private bundle unavailable | Sequencer can still front-run/censor; no Flashbots equivalent documented |
| Bridge: canonical OP Stack bridge contract/sequencer risk, 7d challenge delay on exit, wrapped asset risk | L | M | Use canonical bridge for gas; fast LI.FI/Aori/Rabbithole/Relay fallback; keep profit as USDm or bridge small amounts; quotes UNVERIFIED | Bridge counterparty/solver risk; no current profit to bridge |
| Regulatory/legal: stablecoin/gaming reward, sanctions/KYC, jurisdiction | L | M | Public permissionless contracts, no KYC/allowlist on-chain; user confirms own jurisdiction; small size; not legal advice | Could be characterized as gaming/stablecoin activity; no licensing analysis performed |
| Counterparty: Safe admin, Aave pool/oracle, USDm issuer, controller off-chain/keeper dependencies | L | H | Read-only preflight each run; abort on code/role changes; flashloan atomic; no reliance on victim/keeper | Admin safe can pause/upgrade/migrate; Aave liquidity and rate can change |

**Worst-case loss:** if user bypasses guard and executes at live state: gas/bridge ~$0.01–$2 plus attack loss up to **$2.82 pUSD** (optimal flashloan; must fund shortfall or tx reverts losing gas only if underfunded) or **$2.58** at $500 direct capital; with incorrect huge capital, loss ≤ $1.27 gross + costs. At future threshold: only gas/bridge + flash fee covered by reward; if rewarder/pUSD missed assumptions, max loss = gas/bridge ~$2 (flashloan reverts atomically). No principal lock/impaired funds.

## 9. Execution package

Files (all under `broadcast/`):
- `script/Ex77Borrower.sol` — atomic Aave V3 flashloan borrower; deposit→approve→play→claim→withdraw→approve repayment; no constructor args; no keys.
- `script/Ex77Attack.s.sol` — guarded Foundry script reading `PRIVATE_KEY`/env; checks chain 4326, all six code hashes, paused/migration/exclusions, cooldown; computes P=Y·0.4998938816, optimal `X = 3 + sqrt(P·A/f) − A`, expected net; `EX77_PREFLIGHT_ONLY=1` (default dry-run) read-only; broadcast requires `DRY_RUN=0` and meets `EX77_MIN_PENDING_YIELD` (default 13.735 pUSD) and `EX77_MIN_NET_USDM` (default 5), else reverts.
- `run.sh` — preflight + chain-id check + codehash checks + dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES_BROADCAST_EX77`, `PRIVATE_KEY`, and `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX77_LIVE_NO_GO`; prints sender/balance, no key in files.
- `submit.sh` — explicit broadcast wrapper gated by `CONFIRM_BROADCAST=YES_BROADCAST_EX77`.
- `unsigned_tx.json` — unsigned deploy bytecode for `Ex77Borrower` + example `attackFlash(uint256)` calldata (amount 766077197557059900918 at live guard block; aborting/negative now).
- `test/Ex77Fork.t.sol` — live negative controls, historical positive control, future warp gate; `foundry.toml`.

**Exact commands** (run from `broadcast/`; env names only, no keys in files):
```bash
export RPC_URL="https://mainnet.megaeth.com/rpc"   # or own MegaETH RPC; chain id 4326
./run.sh --dry-run        # default: preflight + read-only forge script; no signing/broadcast
# Optional full local fork test (no key):
FORK_RPC_URL="$RPC_URL" LIVE_BLOCK=35105418 forge test --match-path test/Ex77Fork.t.sol -vv

# Broadcast is NO-GO at live state and guarded to revert; only after live pending clears threshold:
export PRIVATE_KEY="0x..."                         # local shell only; never commit/paste
export CONFIRM_BROADCAST="YES_BROADCAST_EX77"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_EX77_LIVE_NO_GO"
export EX77_MIN_PENDING_YIELD=13735000000000000000 # override only after re-deriving live threshold
export EX77_MIN_NET_USDM=5
./run.sh --broadcast
```
Expected live output: `EX-77 preflight` chain 4326, block ~35,106,xxx, pUSD pending ~3.472 pUSD, eligible 1,575.331611, lastHarvest 1,795,978,750, cooldown 3,600, paused=false, migrationPending=false, Aave liquidity 2,447,608.75 USDm, then `Script ran successfully.` in `PREFLIGHT_ONLY` dry-run. With `EX77_PREFLIGHT_ONLY=0 DRY_RUN=0` at live state the script **reverts**: `EX77 NO-GO: pending yield below break-even guard` (evidence `broadcast_guard_revert.log`); preflight expected net at block 35,106,516 = −2.816715 pUSD, amount 766.077 USDm.

**Preflight checks / abort conditions:** RPC chain id ≠ 4326; any of six code hashes mismatch; pUSD paused/migration pending; vault/prize/feepool exclusion changed; cooldown not elapsed; pending < MIN_PENDING_YIELD; expected net < MIN_NET_USDM; flash amount ≤ ticket 3 or ≥ Aave aToken USDm liquidity; `PRIVATE_KEY` missing for broadcast; `CONFIRM_BROADCAST`/`ACKNOWLEDGE_NO_GO` missing. **Fork evidence:** `evidence/fork_test.log`, `evidence/broadcast_dryrun.log`, `evidence/broadcast_guard_revert.log`.

**Private-mempool submission:** no MegaETH private-mempool/builder endpoint documented; submit single atomic tx directly to official/sequencer RPC (`RPC_URL`; no public mempool). Do not split the attack across transactions. **Rollback/exit if first tx lands but second fails:** the attack is a single tx (`Ex77Borrower` deploy then `attackFlash`; if deploy lands but attack fails, deployed empty borrower has no funds; only gas lost; retry/recompute). Inside `executeOperation`, any revert unwinds the whole flashloan; no partial state or stuck funds. If `attackFlash` succeeds but USDm remains in borrower (should equal lastProfit), sweep with a small `sweep` not included; no funds retained by design (profit remains contract balance after repayment—use contract address to withdraw; note `lastProfit` records it; user can call a sweep or deploy receiver; current NO-GO). At future success, profit stays in `Ex77Borrower`; retrieve via a sweep/selfdestruct not in script — parent/user should add sweep before real use; current package designed for simulation/guarded template only. (Caveat noted for parent; no GO.)

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The vulnerability is real, live and exactly reproduced historically, but at live pin block 35,105,418 the exploit is unprofitable at every size: optimum Aave flashloan nets **−2.817 pUSD**, $500 direct capital nets **−2.584 pUSD**, unbounded own capital asymptote is **−1.265 pUSD**; positive yield requires ≥**13.732339 pUSD** pending (~65.43 days, 2027-02-25T11:42:31Z) for zero net and ≥**27.627160 pUSD** (~154.02 days, 2027-05-25T01:56:13Z) for $5 net at measured 0.15683908 pUSD/day. No permissionless trigger can manufacture the missing yield; waiting is not a lock (no principal), so `maturity_gated`/`triggerable_conditional` do not apply today. **What flips the verdict:** live `pendingYieldAssets` crossing ~13.73 pUSD (ideally ≥27.6 pUSD for >$5) with cooldown elapsed, unchanged code hashes, and Aave USDm liquidity sufficient; then re-verify economics at live state (category would become `executable_within_budget`/`triggerable_conditional` with gas-only flashloan capital and atomic execution). If owner pauses/migrates or another `play()` harvests, reset.

**Residual caveats for parent:** controller/game source is decomp/trace-verified rather than verified Solidity (pUSD source verified); future accrual projection assumes constant rate; bridge/USDm exit quotes UNVERIFIED (LI.FI 429); `Ex77Borrower` leaves profit in contract—add sweep before any future real execution; no keys/secrets/RPC URLs stored.

## 11. Evidence index

- `evidence/block_35105418.json` — pinned MegaETH block header (`0xb1058b7e...`, timestamp 1797902429).
- `evidence/block_33181738.json` — historical proof pin header (`0x44f9e46e...`, timestamp 1795978749).
- `evidence/rpc_reads_live.json` — raw RPC calls/results: pUSD/Game/Rewarder/Aave/USDm/adapter balances, exclusions, cooldown, historical reads (chain id 4326; no URL/key stored).
- `evidence/code_hashes.json` — live code sizes/hashes vs dossier; source transition note.
- `evidence/pUSD_verified_source.sol` — verified StableYieldWrapper source (from linked dossier artifact).
- `evidence/fork_test.log` — Foundry fork tests: live negative controls, historical real Aave flashloan +129.891530 USDm, future warp matrix at blocks/day offsets.
- `evidence/broadcast_dryrun.log`, `evidence/broadcast_guard_revert.log` — guarded dry-run and expected live NO-GO revert (`EX77 NO-GO: pending yield below break-even guard`).
- `evidence/calculations.json` — exact arithmetic, split ratio, thresholds, dates, capital, projections.
- `evidence/exit_bridge_checks.json` — canonical MegaETH bridge addresses/times/risks, fallbacks, USDm/Aave liquidity, UNVERIFIED quotes.
- `evidence/liveness.json` — chain id/head at 2026-12-22T01:41:12Z (ETH 26,682,712; MegaETH 35,106,662) and pinned block lag.
- `evidence/UNVERIFIED.md` — exact blockers: bridge/DEX quotes, future rate, private mempool/competition, controller/game source.
- **UNVERIFIED:** live LI.FI/third-party bridge quotes (HTTP 429); USDm→USDC/ETH direct DEX depth and reverse 1:1 bridge; future yield rate persistence; MegaETH private-mempool nonexistence/ordering guarantees; controller/game verified source (bytecode hashes + fork behavior exact).
