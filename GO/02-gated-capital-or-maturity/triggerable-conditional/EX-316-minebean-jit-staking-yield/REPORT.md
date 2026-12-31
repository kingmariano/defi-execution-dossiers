# EX-316 — MineBean — Base

**Verdict:** GO · **Category:** `triggerable_conditional`
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T02:10:14Z / Base block **77,031,193** (hash `0xe6999504…bd80d`)
**Dossier:** `extractables/conditional/EX-316-minebean-jit-staking-yield.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Live bug confirmed in unchanged Base bytecode: `Staking.deposit()`/`withdraw()` have no time lock or snapshot, and permissionless `Treasury.executeBuyback()` calls `Staking.distributeYield()`, which instantly raises `accYieldPerShare` using the post-deposit `totalStaked`. A same-tx JIT stake captures a pro-rata slice of the 10% staker yield with principal returned immediately.
- We also found and fork-proved a larger path on the same Treasury/Bean contracts: Bean's `getOracleTWAP()` is a plain average of the last 5 tick snapshots (`MIN_SNAPSHOT_INTERVAL=6` blocks, updated only on AMM transfers). Buying 0.32 ETH of BEAN pushes spot >100 ticks below TWAP and blocks `canExecuteBuyback()` for every actor (including the live bot `0x4046…` that executed the last 3 buybacks); 3 tiny 1e12-wei buys spaced ≥6 blocks refresh 4 of 5 snapshots (still blocked); the final atomic tx does the 5th tiny buy + JIT deposit + `executeBuyback()` + `claimYield()` + `withdraw()` + BEAN sale.
- Fresh pin **77,031,193**: `vaultedETH = 0.085071999961311007 ETH` (< 0.1 threshold), `canExecuteBuyback() = (false, "Below threshold")`, `totalStaked = 37,811.606139130826464925 BEAN`, `totalBuybacks = 5,203`. The last 4 buybacks were **1.43 days apart on average**; measured vault accrual is **0.07045 ETH/day**, projecting the next threshold in **~5.1 h (~2026-12-30T07:00Z)**. The threshold is also permissionlessly manufacturable via GridMining `deploy()` (net fee cost ~0.0165 ETH, needs >$500 total capital with the BEAN position), so the recommended route is to wait.
- Fork proof at pin (0.32 ETH): bought 4,293.109019226252439855 BEAN; after the gate, buyback spent 0.1 ETH and yielded 1,133.318698656508990637 BEAN total (113.331869865650899064 to stakers); attacker captured **11.555733407140797709 BEAN** and sold all BEAN for **0.337175230542902655 ETH**, net **+0.017171230542902655 ETH** = **$26.41 gross** at Chainlink ETH/USD $1,538.24836376, **≈ $26.05 net** after Across/L1/Base costs. All-in capital for 0.32 ETH is **≈ $492.31** (≤ $500). Absolute minimum for ≥$5 net is ~0.0523 ETH (~$80.6 at pin).
- **Verdict GO — `triggerable_conditional`:** live, unprivileged, fork-proven, capital under $500; gate is the 0.1 ETH vault threshold (~5 h wait, <24 h; no protocol lock; trigger permissionlessly manufacturable but waiting is cheaper). Dominant profit is the TWAP-manipulated buyback sandwich (~$25.2), with JIT staker yield adding ~$1.15. Confidence MEDIUM due live competitor bot and the wait/price exposure.

## 1. Dossier re-derivation against live state

**Chain/addresses/code at pin 77,031,193 (2026-12-30T02:10:14Z; hash `0xe699950414aff2593b82e4b5bfc01da798fc2f22ac113290def234d8b24bd80d`, parent `0xe88ead54…`):**

| Role | Address | Live code size / codehash |
|---|---|---:|
| Bean (ERC20) | `0x5c72992b83E74c4D5200A8E8920fB946214a5A5D` | 8,617 / `0xf7d8e38226380602727838c7bf9fa76140b64335d2370a8cb52c08d58661c0d5` |
| Staking | `0xfe177128Df8d336cAf99F787b72183D1E68Ff9c2` | 7,934 / `0xde26afe45a6c006bb40e7f5ee0a6ae956aa0e064acbcec6e8d40817ab12a5c68` |
| Treasury | `0x38F6E74148D6904286131e190d879A699fE3Aeb3` | 6,600 / `0x9d1ca581ffc7f9b6f11849e5057f0e9987507827ad0007c898c69533169b0c8a` |
| GridMining | `0x9632495bDb93FD6B0740Ab69cc6c71C9c01da4f0` | 15,256 / `0x90775b15b8b64e9f26b090f18bb697cf7cd04b67483e47ec50d55bdd9a2d6847` |
| AutoMiner | `0x31358496900D600B2f523d6EdC4933E78F72De89` | 13,641 / `0x9e43a4538235e46c104716c41a24038bca75d815b3abf283f4f007855eb898e6` |
| Uniswap v4 PoolManager | `0x498581fF718922c3f8e6A244956aF099B2652b2b` | 24,009 / `0x83b2af6e9f3158defc2811cbcb0db71ecf8b2ba2abea39c39e370ac5c6f43eb6` |

All four core code sizes match the dossier address map (8,617 / 7,934 / 6,600 / 15,256) and verified sources (Bean, Staking, Treasury fetched via Etherscan V2 at chainid 8453; `evidence/Treasury_verified_source.sol`). Bean owner = `0x0` (renounced), `minterFrozen=true`, `minter=GridMining`; Staking/Treasury/GridMining owner = EOA `0x837C94A71672BF95313bA41418b70A22164d7c21` (no code); AutoMiner = `0x3135…De89`.

**Deployed bug path:**
1. `Staking.deposit(amount)` calls `_updateRewards` (sets debt only when balance >0), transfers BEAN, adds `totalStaked`, sets `userRewardsDebt[user]=accYieldPerShare`; no lock/cooldown/snapshot (`deposit`/`withdraw` both `nonReentrant` only). `Staking.minStake = 0.1 BEAN`; `compoundCooldown=1 day` affects only auto-compound fee reserve, not withdraw.
2. `Treasury.executeBuyback()` is external/nonReentrant, permissionless when `vaultedETH >= buybackThreshold` (0.1 ETH), `isTWAPReady()`, `poolConfigSet` and `(spotTick >= twapTick - slippageBps)` (i.e. reverts only when spotTick < twapTick and `twapTick-spotTick > 100`). It swaps all vaulted ETH via v4 `PoolManager.unlock` (pool ETH/BEAN, `poolFee=10000` = 1%, tickSpacing 200, hooks 0), burns 90%, transfers 10% to `Staking` and calls `distributeYield(toStakers)`.
3. `_distributeYield` does `accYieldPerShare += amount*1e18/totalStaked` at current `totalStaked`; `_updateRewards` then credits `(accYieldPerShare-debt)*balance/1e18`; `claimYield` transfers pending BEAN; `withdraw` returns principal.
4. **TWAP weakness (new):** Bean `_updateTickSnapshot()` stores `(tick, blockNumber)` in a 5-slot ring on any AMM-involving transfer, at most once per `MIN_SNAPSHOT_INTERVAL=6` blocks. `getOracleTWAP()` is the unweighted mean of the 5 stored ticks; `canExecuteBuyback` and `executeBuyback` compare spot to that mean with `slippageBps=100`. Five snapshot updates (buy + 4 tiny buys spaced ≥6 blocks) fully rotate the average, so a 0.32 ETH buy can be made TWAP-valid for the attacker's own atomic trigger. Buyback also has no min-out/slippage output check.

**Live state read (raw calls in `evidence/raw_state_pin_77031193.json`):**

```
Treasury.vaultedETH() @77031193 -> 85071999961311007 wei (0.085071999961311007 ETH)
Treasury.buybackThreshold() -> 100000000000000000 (0.1 ETH)
Treasury.canExecuteBuyback() -> false, "Below threshold"
Treasury.totalBuybacks() -> 5203 ; totalBurned 281550.785042794484088287 BEAN ; totalDistributedToStakers 31283.420560310498234671 BEAN
Treasury.poolFee() -> 10000 ; poolTickSpacing() -> 200 ; poolConfigSet() -> true ; slippageBps() -> 100
Staking.totalStaked() -> 37811606139130826464925 (37,811.606139130826464925 BEAN)
Staking.accYieldPerShare() -> 2307004195818042712 ; totalYieldDistributed() -> 31275918953360651588876 (31,275.918953360651588876)
Bean.totalSupply() -> 186358075202817929141576 (186,358.0752) ; totalMinted() -> 488,874.6 ; minterFrozen true
Bean.getPriceDeviation() -> spotTick 96467, twapTick 96465, dev 2
Bean.getTickHistory() -> [(96465,77028543),(96465,77029353),(96466,77029793),(96466,77029958),(96467,77031043)]
v4 slot0 -> sqrtPriceX96 9845576699026611387455231027111, tick 96453 ; active liquidity 281056451857497808276
Chainlink ETH/USD Base 0x7104…Bb70 latestRoundData -> answer 153824836376 (8 dp = $1,538.24836376), updatedAt 1798596541
DEXScreener/on-chain v4 price: BEAN ≈ $0.09976 ; v4 TVL ≈ $7,038 (only liquid venue)
```

**Reachability / guards:** all contracts code-present and unchanged; Treasury and Staking not paused; `executeBuyback` permissive once threshold+TWAP; GridMining `gameStarted=true`, `currentRoundId=390,901`, live 60s rounds feeding 10% of losers-after-admin to Treasury (`VAULT_FEE_BPS=1000`, `ADMIN_FEE_BPS=100`, `_settleNoWinners` sends 99% of deployed to vault). No role/signature/KYC gate on Staking or buyback.

**Difference table — dossier vs live:**

| Dossier claim (pin 74,649,687 / snapshot 76,310,000) | Live observation at pin 77,031,193 | Difference |
|---|---|---|
| vaultedETH 0.100033271253292482 ETH at 74,649,687; `canExecuteBuyback=true`; block 76,310,000 snapshot 0.054902634353547685 ETH | **0.085071999961311007 ETH; `canExecuteBuyback=false "Below threshold"`** | Four real buybacks occurred after dossier pin (blocks 74,649,688, 75,324,008, 75,963,584, 76,497,421); vault rebuilt from 0.0549 to 0.0851 (85% of threshold) |
| totalBuybacks 5,199 | **5,203** | +4 buybacks in 5.49 days (mean interval 1.4257 days; last at 2026-12-28T20:30:59Z) |
| totalStaked 36,431.513344545558399312 BEAN (snapshot 37,548.248) | **37,811.606139130826464925 BEAN** | +1,380.09 BEAN since dossier pin |
| accYieldPerShare 2,291,259,137,831,899,646; totalYieldDistributed 30,695.218785514183530499 BEAN | **2,307,004,195,818,042,712; 31,275.918953360651588876 BEAN** | +580.70 BEAN distributed across 4 buybacks (avg 145.18/event; per-event staker yield 124.47/125.74/168.38/162.11 BEAN) |
| Bean totalSupply 185,221.0521; totalMinted 486,333.6; owner renounced; minterFrozen true | **186,358.0752; 488,874.6; owner 0x0; minterFrozen true** | +1,137.02 supply, +2,541 minted since pin; owner renouncement confirmed |
| Profit ≈ $6.15/event with 50,000 BEAN at BEAN $0.0854775666 | **Fork at pin simulates buyback 0.1 ETH → 1,465.33795219669069718 BEAN total / 146.533795219669069718 to stakers; 50,000 BEAN JIT captures 83.436462252778600000 BEAN ≈ $8.323** | Dossier used 124.47 BEAN event and stale BEAN price $0.08548; corrected live event yield 146.53 BEAN and spot $0.09976; dossier also omitted acquisition cost/liquidity ($7k pool) and TWAP/sandwich path |
| “A flash-borrow inside same tx would need to avoid nesting v4 PoolManager.unlock” | **True for BEAN v4 flashloan; but Morpho Blue zero-fee WETH flashloan works for a small atomic sandwich (~$1.24/event at 0.0124 ETH), and own 0.32 ETH + multi-block TWAP refresh unlocks $26.05** | Dossier considered only BEAN flash loan; missed TWAP snapshot manipulation and live bot precedent (`0x4046…` uses Morpho WETH flashloan) |
| “Capital gate is a BEAN balance at transaction start (existing holder/OTC loan)” | **0.32 ETH own capital buys BEAN on the only v4 pool; all-in $492.31 < $500; absolute min ~$80.6 for ≥$5 net** | Dossier's 50k BEAN = ~$4,988 is far over budget; $500 budget still profitable after source/TWAP strategy |
| Claimed trigger can only be front-run/wait for threshold | **Permissionless manufacture exists via GridMining deploy() across all 25 blocks (T≈0.1571 ETH → vault +0.01493 ETH; net fee cost ~0.0165 ETH), but natural accrual gives threshold in ~5.1h** | Confirms conditional gate; adds honest manufacture route and cost |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** Across SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`. Live quote (`evidence/bridge_quotes.json`): send `0.3200296 ETH` → `0.319999979820959340 WETH` on Base, fee `0.000029620179040660 ETH` (`~$0.0456`), fill ~2s; unwrap WETH `0x4200000000000000000000000000000000000006` to ETH on Base. L1 deposit gas ~150k × 0.08548 gwei = `0.000012822 ETH` (~$0.0197). Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` `depositETH` (~1–5 min, no Across fee but higher L1 gas) or CEX ETH/USDC withdrawal. Gas token on Base is native ETH; same transfer covers gas. Minimum Across deposit ~0.0003246 ETH.
- **Base → ETH:** Across Base SpokePool `0x09ae…EC64` → Ethereum SpokePool `0x5c7B…35C5`; live quote for the expected `0.337172305429026550 ETH` exit: output `0.337001884824265303 WETH` on Ethereum, fee `0.000170420604761247 ETH` (`~$0.2621`), fill ~6s; unwrap WETH→ETH on L1 (~$0.005 gas). Fallback: Base L2StandardBridge `0x4200000000000000000000000000000000000010` (7-day challenge) or CEX. Minimum ~0.0003246 ETH.
- **Gas-token acquisition:** Base gas is ETH; the 0.32 ETH bridged covers 0.32 capital plus ~$0.07 funding; optionally bridge 0.321 ETH for gas buffer. Base gas at pin baseFee 5,000,000 wei; full strategy ~2.4M gas ≈ 0.0000144 ETH (~$0.022) + L1 data fee est ~$0.01.
- **Net repatriated value:** gross strategy profit at 0.32 ETH `0.017171230542902655 ETH` = `$26.4136`; all-in costs itemized `$0.3646` (Across in $0.0456 + L1 deposit gas $0.0197 + Base gas $0.0222 + Base L1 data ~$0.010 + L1 unwrap ~$0.005 + Across out $0.2621); **net ≈ $26.05**. All-in upfront capital: `0.32 ETH ($492.2395) + $0.0456 + $0.0197 + $0.010 = $492.31` (headroom $7.69).

## 3. Private mempool / front-running

- Base is an OP Stack L2 with a centralized sequencer; there is **no public mempool** and we found **no verified Flashbots Protect / MEV Blocker / bloXroute private relay for Base**. Submit directly to the Base sequencer RPC (`RPC_URL`) or a private low-latency endpoint; the sequencer sees pending txs and orders them.
- The staged buy/refresh transactions are visible on-chain, but the 0.32 ETH buy pushes spot tick >100 below the 5-snapshot TWAP, so `canExecuteBuyback()` is `false` (`Price deviation too high`) for every actor — including the live bot — until all 5 snapshots are refreshed. A copycat can only execute the buyback if it also performs 5 spaced snapshot updates; the final `attack` tx atomically performs the 5th snapshot update + JIT + `executeBuyback` + `claimYield` + `withdraw` + sell, so there is no window where a competitor can call `executeBuyback` on the old TWAP. Once the final tx is in flight, a sequencer/copycat could reorder it only by replicating the whole setup or triggering after its own refresh; if a competitor triggers the buyback first, our held BEAN benefits from the buyback price impact and can be sold manually (`rescue()` returns BEAN if desired).
- **Live competitor evidence:** contract `0x404643B19d799dD45883Cb694E76319813630Beb` (owner EOA `0x609B43f0919639ba9215E24Bea4cd0Aa212DF97B`) executed the last 3 buybacks (blocks 75,324,008 / 75,963,584 / 76,497,421). Its tx `0xf347ec…` used a **Morpho Blue WETH flashloan of 0.012397612899541852 WETH** (repaid same amount, 0 fee), a v4 pre-buy of 211.4168 BEAN, a post-buyback sale for 0.01326735 ETH, plus two `compoundFor` fees (0.0005 ETH); `lastProfit()` = `0.001369737921517244 ETH` (~$2.11). It cannot pass the TWAP check while our buy keeps spot deviated >100 ticks; it may still refresh snapshots itself, so monitor and submit your final tx promptly.
- Residual ordering risk: Base sequencer censorship/reordering of the final atomic tx; low because profit is only ~$26 and setup is visible only after 5 refresh txs; medium because the existing bot is active.

## 4. Flashloan feasibility

Tested every hypothesis with live reads (`evidence/raw_state_pin_77031193.json`, `evidence/calculations.json`) and fork proofs (`evidence/fork_*.log`):

| Hypothesis | Provider / asset / amount | Fee / repayment | Result |
|---|---|---|---|
| 1. Atomic flashloan of required asset **BEAN** | Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` BEAN balance **0**; Aave DataProvider `getReserveTokensAddresses(BEAN)` returns three zero addresses (not listed); Balancer V2 Vault `0xBA12…F2C8` BEAN balance **0**; Morpho Blue `0xBBBB…FFCb` BEAN balance **0**; Uniswap V3 BEAN/WETH 3000 & 10000 pools `liquidity=0` (dust 0.274/0.103 BEAN); Uniswap V2 pair `0x5cd9…42ba` holds only 0.004712 BEAN; only Uniswap v4 PoolManager holds 36,923.6389 BEAN | v4 flash take only via `PoolManager.unlock`; no fee but **repayment must happen inside unlock** | **Impossible**: v4 take requires `unlock`; `Treasury.executeBuyback` calls `poolManager.unlock` internally and reverts nested with `AlreadyUnlocked` (fork test `test_v4_flashloan_nested_unlock_reverts` returns error selector `0x90bfb865…` after taking/depositing BEAN). All external lenders hold 0 BEAN. |
| 2. Acquisition-only flashloan **WETH/ETH** | Morpho Blue WETH liquidity **93,942.219335382771888970 WETH** (live), `flashLoan(address token,uint256,bytes)`, **0 fee** (live bot tx repays exact principal; fork test repays exact 0.0124 ETH); Aave V3 Pool WETH balance 171.659 WETH, premium 5 bps; Balancer Vault 20,978.73 WETH | Morpho 0 fee; Aave 0.05% | **Feasible only small**: fork test borrows 0.0124 WETH, buys 211.4 BEAN, executes buyback, sells, repays exact WETH: net **+0.000805430223191570 ETH** (~$1.24) without JIT; **+0.000855533641931321 ETH** (~$1.32) with JIT. Cannot scale atomically: buying >~0.0124 ETH moves spot tick >100 below the 5-snapshot TWAP and `executeBuyback` reverts `Price deviation too high` (fork test `0.31 ETH buy, no refresh` → `canExecute=false`). To use a larger borrow one must refresh TWAP across blocks, which is impossible inside an atomic flashloan. Atomic small route is loopable (~$1.3/event) but < $5 per event. |
| 3. LP / receipt / PT token flashloan | No v4 ERC20 LP token (positions are NFTs); v3/v2 LP dust; Staking has no receipt token (internal StakeInfo only); no PT/principal token for BEAN | n/a | **Not applicable/not available**; stealing/borrowing LP cannot create the needed staked balance, and Staking shares are just accounting. |
| 4. Flashloan + collateralized loop | To fund 0.32 ETH of BEAN with borrowing requires overcollateralized debt >$600 at typical 70–80% LTV (Aave/Morpho); still cannot refresh TWAP atomically to bypass the 1% deviation check | 5 bps+ borrow rate | **Not viable / dominated** by own 0.32 ETH capital; exceeds $500 budget and does not solve multi-block TWAP snapshots. |
| 5. Cross-chain / non-atomic substitute | Own ETH bridged Ethereum→Base via Across (0.3200296 ETH in, ~$0.046 fee), buy BEAN in tx1, refresh snapshots across 6-block gaps (~5s at Base ~0.2s blocks), final atomic JIT+buyback+sell | $0.365 all-in costs | **Used / recommended**; live, fork-proven, all-in capital $492.31. |
| 6. Final determination | — | — | **`flashloan_feasible=true`** for the small Morpho WETH atomic sandwich (0 fee), **impossible** for BEAN/nested v4, **unnecessary** for the recommended full extraction (own 0.32 ETH within $500; flashloan cannot span the 5-snapshot TWAP refresh). Recorded: provider Morpho Blue `0xBBBB…FFCb`, fee $0. |

## 5. Minimum capital and loopability

- **All-in recommended capital (0.32 ETH):** principal 0.32 ETH × $1,538.24836376 = **$492.2395**; Across in fee $0.0456; L1 deposit gas $0.0197; Base gas/L1 data ~$0.032 = **$492.31** (≤ $500, $7.69 headroom). Exit costs (~$0.267) paid out of proceeds; net $26.05.
- **Size scan at pin (fork, net ETH profit per 1 ETH = measured loop with 4 tiny refresh swaps):**

| Buy ETH | Gross net ETH | Gross USD @$1538.25 | Net after $0.365 costs |
|---:|---:|---:|---:|
| 0.02 | 0.00137103 | $2.11 | $1.74 |
| 0.04 | 0.00269460 | $4.14 | $3.78 |
| 0.05 | 0.00333928 | $5.14 | $4.77 |
| 0.06 | 0.00397287 | $6.11 | $5.74 |
| 0.07 | 0.00459558 | $7.07 | $6.70 |
| 0.08 | 0.00520762 | $8.01 | $7.65 |
| 0.10 | 0.00640057 | $9.85 | $9.48 |
| 0.15 | 0.00921035 | $14.17 | $13.80 |
| 0.20 | 0.01179157 | $18.14 | $17.77 |
| 0.25 | 0.01416452 | $21.79 | $21.42 |
| 0.28 | 0.01549602 | $23.84 | $23.47 |
| 0.30 | 0.01634751 | $25.15 | $24.78 |
| 0.31 | 0.01676278 | $25.78 | $25.42 |
| **0.32** | **0.01717123** | **$26.41** | **$26.05** |
| 0.40 (over budget: $615) | 0.02020686 | $31.08 | $30.72 |

- **Minimum capital for ≥$5 net:** ~0.0523 ETH = **$80.6 all-in** (interpolated from 0.05/0.06 scan; 0.05 ETH nets $4.77 after costs, 0.06 ETH nets $5.74). The $500-budget maximum is **0.324 ETH** (buy $498.39 + fees ~$0.08 = $498.47) with gross $26.65 and **net ≈ $26.28**; `verdict.max_profit_usd=26.28`. The package defaults to 0.32 ETH for fee/price headroom and `verdict.min_capital_usd=492.31` is the all-in capital of the recommended package.
- **Loopability:** yes, repeatable at **each buyback threshold crossing** (observed 4 events in 5.49 days; mean interval **1.4257 days** = 123,182s; latest 3 intervals 134,864 / 127,915 / 106,767s). Per-loop profit at 0.32 ETH ≈ **$26.05 net** (dominant buyback sandwich ~$25.0 + JIT yield ~$1.15); after each loop ETH returns to owner, so the same 0.32 ETH can be reused or compounded. Binding constraint: **waiting for `vaultedETH >= 0.1 ETH`** and BEAN price risk while holding; no protocol lock. Stop condition: abort if `vaultedETH` accrual stalls, `canExecuteBuyback` remains impossible due TWAP/live bot, `Staking.totalStaked` changes dramatically, or `profitBean` guard fails; after a competitor buys back first, sell/rescue BEAN rather than retry. Decay: each buyback spends 0.1 ETH and burns 90% of bought BEAN, so repeated buybacks move BEAN price up / reduce BEAN received per 0.1 ETH; however USD value of staker yield is roughly fixed at ~10% of 0.1 ETH minus slippage (~$10–15), and sandwich capture scales with pool price impact; larger pool price increases reduce BEAN quantity but not USD much. No hard loop cap until GridMining game/volume stops or pool liquidity changes.

## 6. Maximum profit and siblings

- **Optimized under $500:** max net **$26.28** at 0.324 ETH all-in ($498.47); recommended 0.32 ETH net **$26.05**; max gross at 0.32 ETH is $26.41 before $0.365 costs. All figures bounded by budget and by live v4 pool depth (~$7,038 TVL; at 0.32 ETH buy output 4,293.11 BEAN, avg price ~$0.1147 vs spot $0.0998, and post-buyback sale 4,304.71 BEAN → 0.33718 ETH). At 50,000 BEAN (not budget-viable: ~$4,990) pure JIT only yields 83.44 BEAN ≈ $8.32/event.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| MineBean Treasury+Staking+Bean (primary) | Base | `0x38F6…Aeb3` / `0xfe17…F9c2` / `0x5c72…5A5D` | 0.085 ETH vault + 37,811.6 BEAN staked; v4 pool ~$7,038 | **$26.05 net at 0.32 ETH** ($26.28 max under $500) | LIVE, fork-proven, gate ~5.1h | `evidence/raw_state_pin_77031193.json`, `evidence/fork_full_strategy_run.log` |
| Live competitor bot (executes buybacks) | Base | `0x404643B19d799dD45883Cb694E76319813630Beb` owner `0x609B…F97B` | Morpho WETH flashloan 0.0124 ETH; no inventory | $2.11/event (its historical profit) | LIVE, active on last 3 buybacks; capped by 100-tick TWAP check | `evidence/live_bot_tx.json` |
| Bean v3/v2 pools | Base | v3 `0x6945…1545` / `0xF855…5165`; v2 `0x5cd9…42ba` | v3 liquidity 0; v2 0.004712 BEAN/0.00000043 WETH | $0 | dust, no liquidity | `evidence/raw_state_pin_77031193.json` |
| Other MineBean deployments/chains | — | address map 28 Base deployments; chains claimed Base only | no other factory/Staking/Treasury | $0 | none found | `evidence/siblings_dupes.json` |
| JIT-family overlap check | — | EX-25 Atrium (Cardano), EX-42 Arrowfarm, EX-77 Chisino (MegaETH), EX-117 Ming (BSC), EX-249 Arable, EX-291 PowerCity, EX-405 AltLayer | different protocols/chains | n/a | no duplicate target; EX-316 unique | grep over 416 `pocs/INDEX.csv`, `extractables/`, reports |

- **What caps total:** $500 budget (0.324 ETH max) and v4 pool depth/tick liquidity; per-event Treasury inflow fixed at 0.1 ETH every ~1.43d (90% burned, 10% staker yield); competitor bot race; BEAN price risk while waiting.

## 7. Timing, locks and maturity

- **Gate:** `Treasury.vaultedETH() >= buybackThreshold()` (0.1 ETH) and `canExecuteBuyback()` TWAP/slippage check. At pin vaultedETH = 0.085071999961311007, remaining **0.014928000038689 ETH**. Last buyback at block 76,497,421 (2026-12-28T20:30:59Z); elapsed 1.2356 days at pin vs mean interval 1.4257 days; measured accrual from 02:10→02:30 observable blocks = **0.07045 ETH/day**, projecting threshold in **~5.09 h = ≈2026-12-30T07:00Z** (if GridMining volume continues at recent rate; worst case slower if game activity stops).
- **Permissionless manufacture:** `GridMining.deploy(blockIds)` is permissionless; deploying T across all 25 blocks in an active 60s round makes you the winner on every block (assuming no others outbid proportionally), pays 1% admin + 10% of losersAfterAdmin (0.09504T) to Treasury vault, and returns ~0.89496T to you as winner. To add the missing 0.014928 ETH requires **T = 0.15710 ETH**; net fee loss ≈ 0.10504T = **0.01650 ETH (~$25.4)** plus risk others share winning block, and capital + BEAN position ≈ 0.479 ETH ($737) > $500. It is permissionless but economic only marginally if done with larger size (>$500); recommended route waits naturally. `reset()` is permissionless after round end; no role needed.
- **Locks:** no protocol lock. Capital is held as BEAN in the executor while waiting for the threshold (~5 h); the buy/refresh phases take ~5 s (4 × 6-block gaps at Base ~0.2s blocks; actual Base blocks observed 5 blocks/s). No >24h lock/epoch; therefore not `maturity_gated`; wait <24h and permissionless manufacture→ `triggerable_conditional` (consistent with EX-143 precedent).
- **Dated calendar (UTC):** T0 = 2026-12-30T02:10Z pin → fund/bridge ETH to Base (~2s) + deploy executor → buy 0.32 ETH BEAN when ≥6 blocks since last Bean snapshot (~5s) → 3 refresh txs spaced ≥6 blocks (~5s) → wait for `vaultedETH >= 0.1 ETH` (expected **2026-12-30T07:00Z**, T0+4.9h) → final `attack()` atomic (tiny 5th snapshot + JIT + `executeBuyback` + `claim` + `withdraw` + sell, ~2.4M gas) → bridge ~0.337 ETH back to Ethereum via Across (~6s) and unwrap → net ≈ **$26.05** on ~$492.31.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Treasury/Staking/Bean proxy upgrade/owner change or pause (owner EOA `0x837C…`, can change staking/threshold/slippage/pool config) | L | H | Script enforces five codehashes at pin; abort on any change; owner is single EOA (no code) but no upgrade path for these contracts; monitor before each phase | L |
| Smart contract: TWAP/liquidity behavior changes or `executeBuyback` reverts (`PriceDeviationTooHigh`, below threshold, `BuybackFailed`) | M | M | Fork proof at pin; `attack()` reverts atomically if `canExecuteBuyback` false; retry after snapshot spacing; `profitBean > principal` guard | M |
| Market: BEAN price falls while holding BEAN during ~5h wait; thin $7k pool; slippage | M | M | Wait close to threshold (~5h); keep size ≤0.32 ETH; `profitBean` guard; worst-case loss on BEAN decline + ~2% swap fees; can sell/rescue BEAN | M |
| Execution: Base gas/L1 data fee spike; RPC/nonce failure; missed 6-block snapshot spacing; tx reverts | L | L | Base gas tiny; script retries reverts atomically; `_requireSnapshotReady()` enforces gap; private/low-latency RPC; dry-run first | L |
| MEV/front-running: existing bot `0x4046…` or copycat refreshes TWAP/executes buyback first; sequencer reorders/censors final tx | M | M | Buy keeps spot >100 ticks deviated blocking others; final tx atomic (5th snapshot + JIT + buyback + sell); if competitor triggers first, held BEAN appreciates and can be sold/rescued; no public mempool on Base but sequencer sees txs | M |
| Bridge: Across/bridge contract or relayer failure/delay; wrapped WETH unwrap; L1 congestion | L | M | Live Across quotes (~2s in/$0.046, ~6s out/$0.262); fallback canonical Base L1/L2StandardBridge or CEX; keep 0.32 ETH + $0.07 fee; small amount | L |
| Regulatory/legal: permissionless DeFi yield/sandwich activity, sanctions/KYC, jurisdiction | L | M | Permissionless on-chain contracts; no KYC; user confirms own jurisdiction; small size; no legal advice | L |
| Counterparty/admin: single EOA owner can change staking/threshold/slippage/pool config or GridMining autoMiner/VRF; GridMining VRF/Chainlink dependency | L | H | Codehash preflight; read live state immediately before each tx; abort if owner/threshold/pool config changed; no funds locked | M |
| Token behavior: BEAN has owner-renounced supply cap 3,000,000; minting only GridMining; 90% burned per buyback; BEAN transfers to/from AMM restricted by `limited` flag for non-whitelisted (our executor buys/sells via v4 when whitelisted paths? verified in fork) | L | M | Verified v4 swaps on fork at pin; `limited=true` but PoolManager/executor path worked; amount ≤0.32 ETH | L |

- **Worst-case loss:** if the executor buys BEAN and never finds a buyback/price recovers, capital is exposed to BEAN price and AMM roundtrip loss. Measured immediate roundtrip (buy 0.31 ETH → sell immediately, no buyback) loses **0.006377774 ETH ≈ $9.81** (2% pool fee + impact); with 0.32 ETH similar ~$10.1. Worst-case total loss = BEAN position (up to ~$492) + gas/bridge ~$0.4 in a severe BEAN price collapse; practical expected downside if wait/hold ≤ ~$10 plus price drift. No borrowed funds, no protocol lock.

## 9. Execution package

- **Files:** `broadcast/script/Ex316Attack.s.sol` (standalone Foundry script + `Ex316Executor`), `broadcast/foundry.toml`, `broadcast/run.sh` (dry-run default; broadcast requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY`), `broadcast/submit.sh`, `broadcast/unsigned_txs.json`, `broadcast/README.md`.
- **Exact commands (copy-pasteable):**
  - `cd execution-campaign/reports/EX-316-minebean-jit-staking-yield/broadcast && export RPC_URL="<Base RPC>"`
  - Dry-run: `./run.sh --dry-run` (uses fork block 77031193, funds temporary sender, simulates vault top-up only locally, asserts `MIN_NET_WEI` default 0.005 ETH; expected `Result netEth 17171230542902655`).
  - Live: `export PRIVATE_KEY="<from env/secret manager>"; export CONFIRM_BROADCAST=YES; PHASE=deploy ./submit.sh` → set `EXECUTOR`; `PHASE=buy BUY_ETH_WEI=320000000000000000 ./submit.sh`; wait ≥6 blocks since last Bean snapshot; `PHASE=refresh REFRESH_WEI=1000000000000 ./submit.sh` ×3 with ≥6-block gaps; once `Treasury.vaultedETH() >= 100000000000000000`, `PHASE=attack REFRESH_WEI=1000000000000 ./submit.sh`.
- **Env vars (names only):** `RPC_URL`, `PRIVATE_KEY` (live only), `CONFIRM_BROADCAST=YES`, `PHASE` (deploy|buy|refresh|attack for live; full for dry-run), `EXECUTOR`, `BUY_ETH_WEI` (default 0.32e18, max 0.33e18), `REFRESH_WEI` (default 1e12), `FORK_BLOCK` (default 77031193), `MIN_NET_WEI` (dry-run guard default 5e15).
- **Preflight / abort conditions:** chainId 8453; codehash match for Bean/Staking/Treasury/GridMining/PoolManager (hardcoded); `BUY_ETH_WEI` bounds; snapshot spacing enforced (`_requireSnapshotReady` reads Bean `getTickHistory()` block numbers and requires `block.number >= max+6`); `attack()` requires `canExecuteBuyback()` true after its tiny swap and `bal > principal`; otherwise atomic revert; dry-run `netEth >= MIN_NET_WEI`.
- **Simulation/fork evidence:** `evidence/broadcast_dryrun_full.log` (final dry-run), `evidence/fork_full_strategy_run.log`, `evidence/fork_full_strategy_size_scan.log`, `evidence/fork_buyback_jit_negative.log`, `evidence/fork_morpho_flashloan.log`.
- **Private-mempool submission:** Base OP Stack sequencer has no verified private relay; submit direct to the Base RPC (`RPC_URL`) with the staged txs; final `attack` is atomic. Do not submit through a public mempool; do not disclose setup before final tx.
- **Rollback/exit plan:** if `buy` succeeds and later phase aborts, call owner-only `rescue()` (or manual v4 sell) to recover BEAN/ETH; if `attack` reverts, no state changed and BEAN remains in executor; retry when threshold/TWAP ok; if a competitor triggers the buyback first, sell/rescue BEAN (price impact favorable); worst-case roundtrip loss ~$10 plus BEAN price drift + gas/bridge.

## 10. Verdict and reasoning

**GO — `triggerable_conditional`.**
- Live state, deployed code, and all-in economics are proven: codehash-pinned contracts at Base block 77,031,193, fork execution of the full non-atomic buy + TWAP-snapshot refresh + atomic JIT/buyback/sell path; expected net at 0.32 ETH **$26.05** (gross $26.41, costs $0.365), max under $500 **$26.28** at 0.324 ETH, all-in capital **$492.31** (< $500). Absolute minimum for ≥$5 net is ~$80.6.
- Category rationale: the dossier called it conditional because `vaultedETH` was below the 0.1 ETH threshold. At fresh pin it is 0.085072 ETH, accruing ~0.07045 ETH/day and crossing in ~5.1 h (~2026-12-30T07:00Z); the trigger is also permissionlessly manufacturable via GridMining `deploy()` (net cost ~0.0165 ETH, needs ~$737 combined capital, so waiting is recommended). Wait <24 h and no protocol lock → `triggerable_conditional` (matches EX-143/WAVE3 rules).
- Flashloan: `flashloan_feasible=true` for small Morpho Blue WETH atomic sandwich (0 fee, ~$1.3/event), but BEAN/v4 flashloan impossible (nested unlock), and own 0.32 ETH is needed for multi-block TWAP refresh; the full extraction is not flashloanable atomically, and flashloan is unnecessary for the recommended route.
- Residual caveats for parent: (i) live competitor bot `0x4046…` triggers buybacks and may refresh TWAP; our buy blocks it but could prompt competition; (ii) BEAN price risk while holding ~5h; (iii) GridMining volume/accrual rate could slow; (iv) code hashes fixed at pin, owner EOA can change threshold/slippage/staking/pool config; script aborts on change; (v) bridge quotes are live Across quotes; only Base gas/L1 data fee estimate is approximate.

## 11. Evidence index

- `evidence/raw_state_pin_77031193.json` — block header, code sizes/hashes, all raw calls at pinned block (Treasury/Staking/Bean/GridMining/PoolManager, v4 slot0/liquidity, tick history, prices, flashloan provider balances, DEX pools).
- `evidence/buyback_history.json` — last 4 `BuybackExecuted` events after dossier pin with block, timestamp, ethSpent, beanReceived/burned/toStakers, tx hash/from/to, intervals.
- `evidence/calculations.json` — exact live state, gate timing, fork results, size scan, recommended execution costs/net/capital, flashloan determination.
- `evidence/bridge_quotes.json` — raw Across API quotes in/out, fee/timing/min/max, L1/Base gas prices, route text.
- `evidence/siblings_dupes.json` — contract map, competitor bot, other pools, duplicate check across 416 pocs/reports.
- `evidence/live_bot_tx.json` — decoded live Morpho flashloan bot tx (block 76,497,421) proving 0-fee Morpho WETH flashloan + sandwich + `lastProfit`.
- `evidence/Treasury_verified_source.sol` — verified Treasury source (codehash pinned).
- `evidence/Ex316Fork.t.sol` + `evidence/fork_buyback_jit_negative.log`, `fork_full_strategy_run.log`, `fork_full_strategy_size_scan.log`, `fork_full_strategy_small_size_scan.log`, `fork_morpho_flashloan.log` — Foundry fork tests/logs (buyback sim, 50k JIT, full strategy, negative no-refresh revert, roundtrip loss, Morpho flashloan, size scans including 0.02–0.20 ETH small sizes used for the ~$80.6 minimum-capital interpolation).
- `evidence/broadcast_dryrun_full.log` — final guarded `./run.sh --dry-run` execution with script events (`netEth=17171230542902655`).
- UNVERIFIED: none blocking. GridMining VRF settlement timing/volume persistence and live competitor behavior are probabilistic (not code unknowns); Base L1 data fee is an estimate ($0.01) and is dominated by the ~$26 profit.
