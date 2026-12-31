# EX-253 — Panoptic V1 — Ethereum mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:20:59Z / Ethereum block `26739804` (hash `0x9eb096dbe8488df1e011534ff4061478e732edeec35fc4127d453841de467aa2`, baseFee `50,746,152` wei)
**Dossier:** `extractables/executable_now/EX-253-panoptic-v1-waac-spoof-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed Panoptic V1 Ethereum code still has the XOR position-list fingerprint bug: an unprivileged EOA can deposit 12 WAAC, mint a 3-leg short T1, and call the 4-arg `CollateralTracker.withdraw(..., spoofed130)` to withdraw 14 WAAC (its own 12 + the pool's 2 tracked WAAC), for **+2 WAAC** profit. Fresh fork at block `26739804` passes (`withdrawn_waac=14`, pool WAAC 4→2, gas 3,547,994) and the main-pool negative control reverts `panic 0x11` because untracked surplus is capped. **But the all-in economics are far below the $5 floor:** 2 WAAC = **$0.6989 gross** at live $0.34945/WAAC; the buy→exploit→sell cycle yields +0.00019770 WETH = **$0.3044 gross** but costs 3,917,958 gas = **$0.3061** at pinned basefee → **-$0.0017 net**; the Aave V3 acquisition-only WETH flash route (5 bps, fork-tested) nets **+$0.0305**; the best case for a **pre-existing 12-WAAC holder** is **+$0.4155 net**. Total tracked `s_poolAssets` across all 167 Ethereum V1 pools is only **$0.8196**; every other pool is dust and Base/Unichain V1 tracked assets are ~$0.003/$0. **NO-GO: live path exists but expected net now ≈ $0.03 (max ≈ $0.42) < $5; direct WAAC flash is impossible (`LOK` reentrancy), and the dossier's Uniswap flash-loan route is wrong.**

## 1. Dossier re-derivation against live state

- **Chain / pin:** Ethereum mainnet chain id 1; pinned block `26739804` (hash `0x9eb0...aa2`, timestamp `1798593659` = `2026-12-30T01:20:59Z`, `baseFeePerGas=50,746,152` wei, gasLimit `60,000,000`). Dossier pin was block `26725274` (`2026-12-28`, baseFee `42,533,021` wei). Raw: `evidence/fresh_block.json`, `evidence/panoptic_live_state_raw.json`.
- **Deployed code (live `eth_getCode` + keccak at pin, unchanged from dossier):**
  - PanopticPool implementation `0x0000000000001B1A7fe31692d107cAA42fb06862` 24,556 B hash `0x21a2947cacc7eacd3b3da27df03ed97b3a7a69c0a8cfc1f8c2561285a9ab1078`
  - CollateralTracker impl `0x000000000001931ac40ff8b16F08E47D2A7CD650` 20,253 B hash `0xfbbb7521cf37a0985eea0b8f91dae78f33dbc444e3bd8c1d52551e4fe4cb4550`
  - Factory `0x000000000000010a1DEc6c46371A28A071F8bb01` 18,523 B hash `0x0c0992...aa59e8`; SFPM `0x...DEdEDd...` 24,542 B hash `0x44828b...c7893`; PanopticMath 13,824 B hash `0xbb4f13...681c`.
  - Pool `0x0000000000007ee9f95090e9Dc21E3D61B6997b2` and CT0/CT1 are 45-byte EIP-1167 clones (unchanged); WAAC `0x30aE41D5f9988D359c733232C6c693c0e645C77E` 9,020 B hash `0x62a333...d1c0a`; Uniswap pool `0xebA623e4F5c7735427a9EF491ecEE082DD4bF6CE` 22,142 B hash `0x6d84ac...6f501`. Raw: `evidence/code_hashes_fresh.json`.
  - Etherscan-verified ABI/source at pin: `abi_CollateralTracker_impl.json`, `abi_PanopticPool_impl.json`, `abi_PanopticFactory.json`, `abi_WAAC.json`; source confirms `CollateralTracker.withdraw(assets,receiver,owner,positionIdList)` 4-arg V1 overload and `PanopticPool._validatePositionList` XOR/leg-count check.
- **Bug path:** `PanopticPool.mintOptions([T1],3,0,-887272,887272)` with T1 (`2550412773238591709918794151367`) opens a 3-leg short; CT0 `s_poolAssets` rises 2→14 after depositing 12 WAAC. `CollateralTracker.withdraw(14, attacker, attacker, spoof[130])` burns shares, checked `s_poolAssets -= 14` passes (14→0), then `validateCollateralWithdrawable` hashes the order-independent XOR spoof list (filler T1's poolId/ts200 plus 129 zero-leg mined fillers; `updatePositionsHash(spoof)==updatePositionsHash([T1])` and countLegs=1) and accepts despite open short leg; then transfers 14 WAAC from the PanopticPool (actual 4→2). The 2 untracked surplus WAAC remain unreachable because `s_poolAssets` is checked (main pool `0x305b` with `s_poolAssets=0` and untracked surplus ~$3.5k reverts `panic 0x11`, fresh negative control `evidence/negative_control_main_pool.log`).
- **Fresh live state at pin:**
  - CT0 asset = WAAC (0 decimals), `getPoolData() = (2, 0, 0)`, `totalAssets()=2`, `totalSupply=1,961,677`; CT1 asset = WETH (18 decimals), `getPoolData()=(2,0,0)`, `totalAssets()=2`, `totalSupply=1,990,907`.
  - PanopticPool WAAC balance = **4** (2 tracked + 2 untracked); CT0 WAAC balance = 0.
  - Uniswap V3 WAAC/WETH pool `0xebA6...`: fee `10000` (1%), `liquidity=3,700,174,570,818`, `slot0 sqrtPriceX96=1,188,342,141,213,318,030,502,147,162,818,025,825`, tick `330486`; reserves **472,449 WAAC / 74.281872637059227293 WETH**; raw price `0.00022497 WETH/WAAC` ⇒ **$0.34645** at Chainlink ETH/USD `$1,539.58` (DefiLlama WAAC `$0.3494455`, ETH `$1,542.04`; used Chainlink for pin consistency). Raw: `evidence/panoptic_live_state_raw.json`, `evidence/top_pools_assets_fresh.json`, `evidence/defillama_prices_fresh.json`.
  - No new Panoptic V1 pools on Ethereum since dossier pin: Etherscan `PoolDeployed` logs from block 26725274 to latest returned none; 167 Ethereum pools enumerated in `evidence/all_pools_getPoolData_fresh.json`; all-pool scan with assets/decimals `evidence/pools_tracked_assets_fresh.json`; total tracked value `evidence/tracked_assets_valuation.json` = **$0.81963** (WAAC 2 = $0.69889, WETH dust $0.06256, USDC $0.03058, BITCOIN $0.02656, ALEPH $0.00103, other dust).
- **Fresh fork tests at block `26739804`** (Infura archive, logs in `evidence/`):
  - `fork_fresh_minimal.log`: `test_waac_exploit_minimal` PASS, gas 3,547,994; `ct0_poolAssets_after=14`, `withdraw_assets=14`, `profit_waac=2`, pool 4→2.
  - `fork_fresh_cycle.log`: `test_buy_exploit_sell_cycle` PASS (live Uniswap router): buy 12 WAAC costs `0.002727036851404488 WETH`; exploit withdraws 14; sell 14 returns `0.002924735167457343 WETH`; gross cycle **+0.000197696316052855 WETH**; gas 3,917,958.
  - `fork_fresh_aave_flashloan.log`: Aave V3 `flashLoanSimple` WETH 0.0028, premium `1.4e12` wei (5 bps); net WETH profit excluding test-contract preexisting WETH (0.2022 WETH accidentally held by Foundry test address on mainnet fork; subtracted) = `0.000196296316052855 WETH`; gas 3,478,258.
  - `fork_fresh_flashloan.log`: Uniswap V3 WAAC pool `flash(address(this),12,0,"")` **FAILS `LOK`** at gas 450,008 because `mintOptions` re-enters the same Uniswap pool during the flash callback lock — direct WAAC flash route impossible.
  - `negative_control_main_pool.log`: `SpoofDrain.t.sol` main pool `0x305b` spoof withdraw reverts `panic 0x11` (checked subtraction), confirming untracked surplus protection.
- **Dossier vs live difference table:**

| Item | Dossier (block 26725274) | Live (block 26739804) | Difference |
|---|---|---|---|
| CT0 `s_poolAssets` / actual pool WAAC | 2 / 4 | 2 / 4 | none; exploit still live |
| Code hashes | all 5 + WAAC/Uni pool verified | identical | none |
| Basefee / ETH | 42.5 gwei / $1,560.90 | 50.746 gwei / $1,539.58 | gas +19%; ETH -1.4% |
| WAAC spot | $0.35254 | $0.34645 (Chainlink) / $0.34945 (DefiLlama) | ~-2% |
| Quote sell 14 WAAC | 0.0029360017 WETH | 0.0029244506 WETH (Quoter) / 0.0029247352 (fork swap) | tiny price change |
| Buy 12 WAAC cost | 0.0027378087 WETH | 0.0027270369 WETH | tiny price change |
| Cycle net | +$0.046 at old basefee | **-$0.0017** at pin basefee | gas increase flips sign; still <$5 |
| Existing-holder net | +$0.45–0.47 | **+$0.4155** | ETH/gas change; still <$5 |
| Uniswap WAAC flash route | claimed net +$0.106 feasible | **impossible — fork reverts `LOK`**; only WAAC pool is same Uni pool; other lender WAAC balances 0 | **dossier wrong** |
| Total tracked (all V1 pools) | $0.843 across 197 pools | $0.8196 across 167 Ethereum pools; Base ~$0.003, Unichain ~$0 | consistent within price change; far below $5 |
- **Dossier error highlighted:** the dossier's realization route 3 ("Uniswap v3 flash loan 12 WAAC from pool 0xeba6 ... net +$0.106") is invalid: the flash callback cannot call `mintOptions` on the same Uniswap V3 pool (reentrancy lock `LOK`, fork-proven), and Aave/Balancer/Morpho/WETH-USDC pool hold 0 WAAC. The only feasible flash is acquisition-only WETH (Aave/Balancer), net +$0.0305 (Aave fork-proven) — far below $5.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** target is **Ethereum mainnet chain 1, the treasury chain itself** — no bridge, no wrapped-asset route, no CEX. Gas token is native ETH held on mainnet; acquisition of optional 12 WAAC via Uniswap V3 WAAC/WETH pool `0xebA6...` (fee 1%, 472,449 WAAC / 74.28 WETH depth; 12 WAAC costs live `0.0027270369 WETH ≈ $4.20`). Minimum capital via Aave flash is only gas (~$0.27) + dust WETH for CT1 deposit (can come from leftover flash WETH); direct self-funded route is 12 WAAC ($4.20) + 2e9 wei WETH ($0.000003) + gas (~$0.31) = **~$4.51**.
- **Target chain → ETH:** same chain, no bridge. Sell 14 WAAC → WETH via Uniswap V3 SwapRouter `0xE592427A0AEce92De3Edee1F18E0157C05861564` exactInputSingle fee 10000 (live quote 14 WAAC → `0.0029244506 WETH ≈ $4.50`; fork swap after exploit `0.0029247352 WETH`), then WETH unwraps 1:1 to ETH. No L1 data fee (L1); gas 3.48–3.92M at 50.7 gwei ≈ **$0.272–$0.306**.
- **Fallbacks:** sell via CoW Swap/1inch or hold WETH; no bridge needed. Net repatriated value at pin: **$0.0305** (Aave acquisition flash) / **-$0.0017** (buy-sell cycle) / **$0.4155** max for a pre-existing WAAC holder. All < $5.

## 3. Private mempool / front-running

- **Exact route:** Ethereum mainnet private RPC/builder: **Flashbots Protect** `REDACTED` (default in `run.sh --broadcast`/`submit.sh`), fallback **MEV Blocker** `https://rpc.mevblocker.io/fullprivacy` or **bloXroute Protect** `https://eth-protect.rpc.blxrbdn.com`; submission command `forge script src/PanopticWAACExploit.s.sol:PanopticWAACExploit --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv` or `./submit.sh`.
- **Copycat/front-run analysis:** the exploit sequence is multiple txs (optional buy, approvals, CT deposits, `mintOptions`, 4-arg `withdraw` with 130-entry spoof list, sell). A public-mempool searcher could see `mintOptions`/`deposit` and copy the spoofed list to withdraw the 2 WAAC first; the whole prize is only $0.70 gross so incentive is low, but private submission or bundling is still required. `mintOptions` itself is public and can be front-run by any actor to consume pool state? The spoof withdraw is per-account; a copycat would need their own 12 WAAC deposit/position; small incentive but possible. Direct flash route is not atomic via the same Uni pool (`LOK`); Aave flash route is atomic in one tx (callback) and therefore cannot be front-run if submitted privately; fork-proven.

## 4. Flashloan feasibility

Tested all hypotheses with live balances and fork tests:

1. **Atomic flashloan of required asset WAAC:**
   - **Uniswap V3 WAAC/WETH pool `0xebA6...`** (`flash(address,uint256,uint256,bytes)`): live WAAC balance `472,449`; fee tier 1% (`10000`); borrow 12 WAAC fee = ceil(12 × 10000 / (1,000,000 − 10,000)) = **1 WAAC** (repay 13 WAAC; exploit yields 14, leaving 1 WAAC). **Fork test fails `LOK`** because callback calls `mintOptions` which re-enters the same Uniswap pool while flash-locked (`evidence/fork_fresh_flashloan.log`). **Impossible.**
   - **Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2`:** WAAC is not a listed reserve; live `WAAC.balanceOf(Pool)=0`; WETH liquidity is in aWETH `0x4d5F47FA6A74757f35C14fD3a6Ef8E3C9BC514E8` = `405,861.730559852792659209 WETH`. No WAAC flash.
   - **Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`:** live WAAC balance **0**; WETH balance **1,215.546914015479450167 WETH**; fee collector `0xce8868...` `getFlashLoanFeePercentage()=0`.
   - **Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb`:** WAAC balance **0**. **Uniswap V3 WETH/USDC 0.05% pool `0x88e6...5640`:** WAAC balance **0**. Raw: `evidence/live_lenders_quotes_fresh.txt`, `evidence/balancer_flash_fee.txt`.
   - **Final direct WAAC flash:** **impossible** — sole WAAC liquidity is the same Uniswap pool required for `mintOptions`, which reverts `LOK`.
2. **Acquisition-only flashloan (borrow WETH, buy 12 WAAC, exploit, sell 14, repay WETH+premium):**
   - **Aave V3 `flashLoanSimple(WETH, 0.0028 ether, params, 0)`:** premium 5 bps (`FLASHLOAN_PREMIUM_TOTAL()=5`) = **0.0000014 WETH = $0.00216**; live aWETH WETH liquidity 405,861.7 WETH. **Fork test PASS** at pin: after buy 12 WAAC (`0.0027270369 WETH`), exploit withdraw 14, sell 14 (`0.0029247352 WETH`), repay `0.0028014 WETH`, net profit **0.0001962963 WETH = $0.3022** before gas; gas 3,478,258 × 50.746 gwei = **$0.27175** → **net +$0.0305**. **Feasible, but < $5.**
   - **Balancer V2 Vault flashLoan(WETH 0.0028)** fee 0, WETH liquidity 1,215.5 WETH: gross +$0.3044 before gas; gas similar ~3.5M → net ~+$0.033; feasible but also < $5. (Aave fork-tested; Balancer math exact from live fee=0 and balances.)
3. **LP/receipt/PT token flashloan:** no WAAC LP/receipt/PT token exists; Panoptic CT0/CT1 shares are internal protocol ERC20 shares with no market/lender; does not help. **Not applicable/impossible.**
4. **Flashloan + collateralized loop:** no lending market accepts WAAC or Panoptic CT shares as collateral; Aave flash route is acquisition-only, not leveraged loop; after one drain WAAC pool `s_poolAssets=0` (2 untracked stuck) so no second loop; other 166 pools are dust. **No loop.**
5. **Cross-chain / non-atomic substitute:** finding is same-chain Ethereum; no cross-chain variant; non-atomic own-capital route (buy 12 WAAC for ~$4.20, exploit, sell 14) fork-tested: gross +$0.3044, gas $0.3061 → **-$0.0017 net** (`evidence/fork_fresh_cycle.log`). Acquisition-only flash is better by $0.032 and atomic.
6. **Final determination:** `flashloan_feasible=true` **only as acquisition-only WETH flash** (Aave V3 Pool, WETH 0.0028, 5 bps = $0.00216 premium, repayment from sale of 14 WAAC; fork-proven net +$0.0305). Direct WAAC flash **impossible** (Uniswap `LOK`; zero WAAC at Aave/Balancer/Morpho). Economically the exploit is **unnecessary to flashloan** (12 WAAC capital ~$4.20 < $500) but all routes are **< $5**; `flashloan_fee_usd=0.00216`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** via Aave acquisition-only flash: **gas only ~$0.272** (3,478,258 × 50,746,152 wei × $1,539.58/ETH = $0.27175; plus 2e9 wei WETH for CT1 deposit, supplied from leftover flash WETH; no upfront principal; small ETH balance buffer ~$0.01–0.10). Conservative direct own-capital route: 12 WAAC purchase `0.0027270369 WETH = $4.199` + 2e9 wei WETH `$0.000003` + gas `$0.306` = **$4.505**. Both well under **$500**; no flashloan fee principal.
- **Loopability:** **single-shot, not loopable.** After the 4-arg withdraw, CT0 `s_poolAssets=0`; 2 untracked WAAC remain in PanopticPool but checked subtraction prevents a second withdrawal (`s_poolAssets=0` -> any withdraw underflows `panic 0x11`). The other 166 Ethereum V1 pools hold only dust tracked values (sum $0.1207 outside WAAC) and each requires acquiring that pool's asset + ≥3.5M gas (>$0.27), so each additional pool is net negative. Binding constraint = total tracked value $0.8196 + gas floor. Cumulative curve: 1 execution max; no time accrual, no epochs, no maturity (`maturity_days=0`, `maturity_date=""`). Stop condition: stop after one; no repeat.

## 6. Maximum profit and siblings

- **Optimized size / live-liquidity cap:** only the WAAC pool `0x7ee9` has material tracked `s_poolAssets` (2 WAAC = **$0.69889** at live spot; 472,449 WAAC pool depth so 14 WAAC trade impact negligible). Gross max = 2 WAAC; net:
  - Fresh capital buy→exploit→sell: gross `0.0001976963 WETH = $0.30437`; gas 3,917,958 = `$0.30610` → **-$0.00173 net**.
  - Aave acquisition flash: gross `0.0001962963 WETH = $0.30221` after 0.00216 premium; gas 3,478,258 = `$0.27175` → **+$0.03047 net**.
  - Pre-existing 12-WAAC holder: sell 14 vs sell 12 incremental = `0.0029244506 − 0.0024745552 = 0.0004498954 WETH = $0.69265`; exploit gas 3,547,994 = `$0.27720` → **+$0.41545 net** (or unrealized 2 WAAC spot $0.6989; still <$5).
- **Arithmetic:** all quoted in `evidence/tracked_assets_valuation.json`, `evidence/live_lenders_quotes_fresh.txt`, fork logs; 2 WAAC=2×$0.3494455=$0.698891; gas_usd = gas × 50,746,152 wei/1e18 × $1,539.58.
- **Sibling table (fresh checks):**

| Target | Chain | Address | TVL / tracked `s_poolAssets` | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Panoptic V1 WAAC/WETH pool | Ethereum | `0x0000000000007ee9f95090e9Dc21E3D61B6997b2` | CT0 2 WAAC ($0.6989), CT1 2 wei WETH; actual 4 WAAC | max net $0.4155 (pre-existing holder) / $0.0305 (Aave flash) | live bug, NO-GO economics | `panoptic_live_state_raw.json`, `fork_fresh_*.log` |
| Panoptic V1 main USDC/WETH pool `0x305b` | Ethereum | `0x000000000000305b8621e2475aee38ab5721d525` | tracked 0 + 0; actual untracked ~$3.5k | $0 (checked subtraction panic 0x11) | negative control | `negative_control_main_pool.log` |
| Other Ethereum V1 pools (165) | Ethereum | list in `all_pools_getPoolData_fresh.json` | sum tracked outside WAAC ~$0.1207 (WETH $0.0626, USDC $0.0306, BITCOIN $0.0266, ALEPH $0.0010, dust) | $0 net (gas > value) | dust / no material | `pools_tracked_assets_fresh.json`, `tracked_assets_valuation.json` |
| Panoptic V1 Base pools (20) | Base block 77031102 | e.g. `0x000294305150d8a7ae938cd0a798549d6d845e97` | WETH 0.000001 ($0.00154), `0x0911...` 0.000001 WETH, others dust; total ~$0.0031 | $0 | sibling dust; no material | `siblings_base_unichain_fresh.json` |
| Panoptic V1 Unichain pools (10) | Unichain block 67848242 | list in `siblings_base_unichain_fresh.json` | all s_poolAssets ≤1 raw; total $0 | $0 | sibling dust; V1.1 EX-254 separate | `siblings_base_unichain_fresh.json` |
| Panoptic V1.1 Unichain | Unichain | separate V1.1 deployment | dossier $3.17 sum but Pyth stale | N/A | sibling family, EX-254 conditional; no duplicate GO | `pocs/INDEX.csv` row EX-254 |
| Panoptic V2 | Ethereum | `0x00000000000011a6...` | EX-21 existing report | $0 guardian lock safeMode 3 | distinct V2 code; overlap checked | `execution-campaign/reports/EX-21-panoptic-v2-fee-accounting-underflow/` |
- **Total cap:** live liquidity + tracked assets cap gross at $0.82 across Ethereum, base/Uni dust; exit via sole 1% Uniswap pool; gas floor $0.27; therefore max net <$0.42.
- **Duplicates/overlap:** checked all 416 `pocs/INDEX.csv` rows and existing reports EX-01..EX-223. EX-21 is Panoptic V2 (different code/lock); EX-254 is Panoptic V1.1 Unichain (same bug family, different chain/deployment, conditional stale Pyth). This EX-253 is the only Panoptic V1 Ethereum dossier; no duplicate GO. Base/Unichain V1 pools dust and not separately numbered; safer to note no material sibling.

## 7. Timing, locks and maturity

- **Gate:** none — the exploit is live and permissionless at the pin; no oracle/epoch/victim/admin action required. Execution window: anytime, but state can be consumed by any actor (pool tracked assets 2 WAAC); once drained, opportunity is gone. Best/only time = now, but expected net $0.03–$0.42 < $5.
- **Locks >24 h:** none; no lock/maturity (`maturity_days=0`, `maturity_date=""`). Capital is recovered in same tx/sequence (except tiny CT1 2e9 wei WETH deposit and gas; CT1 deposit ~$0.000003; could withdraw CT1 with spoof list too but negligible).
- **Dated calendar:** T0 2026-12-30T01:20:59Z pin → optional buy 12 WAAC / Aave flash → exploit/withdraw → sell 14 WAAC → WETH/ETH unwind, all <1 block/minute; no maturity. No way to shorten/bypass needed; no time accrual/loop.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: XOR bug fixed/upgraded, pool drained/state changed, CT withdraw reverts | L | H | Live codehash/impl/asset/poolAssets/pool balance preflight; abort if `poolAssets != 2` or codehash changed; fork test each run | L |
| Market: WAAC/WETH price drop, 1% fee + 0-decimal rounding, slippage, ETH gas/basefee spike | M | M | Live quotes/chainlink; private bundle; max gross $0.70; gas sensitivity: at basefee >~0.054 gwei even Aave route negative; max net $0.42 | M (economics still <$5) |
| Execution: RPC/nonce, sequential tx failure, wrong sender/funding, DEX swap failure | M | M | Guarded script preflight; private RPC; rollback hold shares/close/burn; worst-case 12 WAAC locked if position not closed | M |
| MEV/front-running: copycat copies spoofed list; sandwich sell; builder censorship | M | L | Flashbots Protect/MEV Blocker/bloXroute; Aave route atomic; small prize; use private RPC | L |
| Bridge: no bridge on Ethereum; WETH wrap/unwrap/contract risk | L | L | Same chain; WETH canonical; unwrap 1:1; no bridge | L |
| Regulatory/legal: jurisdiction/sanctions, exploit of live protocol, tax | L | M | Read-only research; no broadcast; consult counsel; NO-GO | L |
| Counterparty: protocol admin/upgrade pause (no owner/admin on PanopticPool observed), Uniswap pool owner/liquidity withdrawal | L | M | Pool immutable clone/verified impl; Uniswap pool liquidity concentrated; monitor depth; small size | L |
| Token behavior: WAAC 0 decimals fee rounding; weird token hooks? | M | L | Live decimals/quote; 14 WAAC quoted; 1 WAAC standalone sell returns 0 (not used); no rebasing | L |

- **Worst-case loss:** live no broadcast. If a user deliberately runs/overrides: gas ~$0.27–$0.31 per attempt; direct route principal 12 WAAC (~$4.20) can be locked in CT0/open short position if later steps fail (must close/burn position to recover; max loss ~12 WAAC + gas ≈ $4.51); flash route atomic reverts → loss only gas (unless non-atomic sequence with own capital). No bridge/lock/carry; worst-case is below $5 but nontrivial relative to $0.03–$0.42 expected net.

## 9. Execution package

- **Files:** `broadcast/src/PanopticWAACExploit.s.sol` (guarded Foundry script; reads `PRIVATE_KEY`, `RPC_URL`, `CONFIRM_NO_GO_OVERRIDE`, optional `BUY_WAAC`, `WRAP_ETH`, `UNWRAP_ETH` from env only; preflight checks chain id, CT assets, Uni pool, `s_poolAssets==2`, pool WAAC>=4, Uni WAAC>=400k, sender legs==0, funding; defaults require `CONFIRM_NO_GO_OVERRIDE=YES`), `broadcast/test/PanopticFork.t.sol` (fork verification buy/exploit/sell at pin), `broadcast/run.sh` (default dry-run preflight + fork test in `/tmp` out/cache; broadcast requires `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES` + interactive BROADCAST and uses private RPC), `broadcast/submit.sh` (Flashbots Protect wrapper), `broadcast/unsigned_tx.json` (12 unsigned steps with placeholder `0x...a11c`, no keys/signatures), `broadcast/foundry.toml`, `broadcast/README.md`; `evidence/` logs/raw data/test source/spoof list.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-253-panoptic-v1-waac-spoof-drain/broadcast
  export RPC_URL="<Ethereum archive/standard RPC>"
  ./run.sh --dry-run                # preflight + fork PASS (withdraw 14 / profit 2 WAAC); no broadcast
  # guarded NO-GO broadcast (requires override):
  export PRIVATE_KEY="<EOA key, env only>"
  CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh --broadcast
  ./submit.sh                       # private-mempool wrapper (Flashbots Protect default)
  ```
- **Preflight/abort conditions / expected output:** chain id 1; impl codehashes `0x21a2...`/`0xfbbb...`; `s_poolAssets==2`; pool WAAC≥4; Uni WAAC≥400,000; sender `numberOfLegs==0`; sender has ETH for wrap/WAAC or ≥12 WAAC; script aborts if `CONFIRM_NO_GO_OVERRIDE != YES`, if withdraw yields ≤12 (no surplus), or state changed. Dry-run prints preflight values (`CT0.s_poolAssets=2 pool_waac_balance=4 unipool_waac_balance=472449`), fork test `[PASS]` with `waac_withdrawn: 14`, profit `+2 WAAC`, `cycle_gross_weth: 197696316052855`; final `DRY-RUN COMPLETE ... NO-GO` (evidence `broadcast_dry_run.log`).
- **Private mempool:** Flashbots Protect default via `PRIVATE_RPC_URL=REDACTED`; fallback MEV Blocker `https://rpc.mevblocker.io/fullprivacy` / bloXroute `https://eth-protect.rpc.blxrbdn.com`; never public mempool; Aave flash route atomic, private submission.
- **Rollback/exit:** if `deposit` lands but `mintOptions` fails: 3-arg CT0 withdraw returns 12 WAAC (minus rounding). If `mintOptions` lands and spoof withdraw fails: 12 WAAC in CT0/open short legs; close/burn position with valid `[T1]` list then withdraw; worst-case loss ~12 WAAC ($4.20) + gas. If sell swap fails after withdraw: hold 14 WAAC (~$4.9 spot? 14×$0.34945=$4.89; quote sell ~$4.50 after 1% fee/rounding) and sell later. No bridge or lock.

## 10. Verdict and reasoning

**NO-GO (`no_go`) — confidence HIGH.** Decisive verified numbers:
1. **Live exploit works but total tracked prize is $0.8196 across all 167 Ethereum V1 pools; WAAC pool is $0.6989 gross (2 WAAC).** All other pools dust; base/Uniswap/other lenders hold no WAAC; base/unichain V1 pooled tracked assets ~$0.003/$0.
2. **All-in net now is far below $5:** buy/sell cycle gross +$0.3044 − gas $0.3061 = **-$0.0017**; Aave V3 WETH acquisition flash net **+$0.0305** (fork-proven); pre-existing 12-WAAC holder max **+$0.4155**. Even with zero gas, gross 2 WAAC = $0.6989 < $5.
3. **Direct WAAC flash impossible:** Uniswap V3 WAAC pool flash reverts `LOK` in callback (fork-proven); Aave/Balancer/Morpho/Uniswap WETH-USDC WAAC balances `0`; dossier's +$0.106 Uniswap flash route is wrong.
4. **Untracked surplus/inaccessible pools:** main pool `0x305b` ~$3.5k untracked protected by checked subtraction (`panic 0x11`); WAAC 2 untracked protected; no role/victim/gate needed but economics fail.
5. **What would flip:** a new V1 pool with ≥~15 WAAC tracked (or equivalent ≥$5 net after gas) or a much larger tracked asset deposit in an existing pool, or gas/basefee falling near zero with a liquid exit for ≥15× current value; no such state at pin. (New Ethereum pool deployments absent since dossier pin.) Residual caveat: basefee fluctuates and can make Aave route slightly negative; verdict unaffected.

## 11. Evidence index

- `evidence/fresh_block.json` — pinned block 26739804 header fields (hash, timestamp, baseFee 50,746,152, gasLimit).
- `evidence/code_hashes_fresh.json` — live code sizes/keccak for factory, SFPM, PanopticMath, pool/CT impls, clones, WAAC, Uni pool.
- `evidence/abi_*.json` — Etherscan verified ABIs (CT impl, Pool impl, Factory, WAAC) at pin.
- `evidence/panoptic_live_state_raw.json` — raw eth_call results (CT0/CT1 getPoolData/totalAssets, WAAC balances 4/0/472449, WETH Uni 74.28187, slot0/liquidity/fee, Chainlink ETH/USD `153,958,118,540`).
- `evidence/all_pools_getPoolData_fresh.json` — 167 Ethereum V1 pools `getPoolData` scan at pin.
- `evidence/pools_tracked_assets_fresh.json`, `evidence/tracked_assets_valuation.json` — 41 pools >1 raw units, assets/decimals/symbols, prices and valuation total $0.81963.
- `evidence/top_pools_assets_fresh.json`, `evidence/live_lenders_quotes_fresh.txt`, `evidence/balancer_flash_fee.txt`, `evidence/quote_buy_12_WAAC.txt`, `evidence/defillama_prices_fresh.json`, `evidence/ct_fresh_state.txt`.
- `evidence/fork_fresh_minimal.log`, `fork_fresh_cycle.log`, `fork_fresh_aave_flashloan.log`, `fork_fresh_flashloan.log` (LOK failure), `negative_control_main_pool.log`, `broadcast_dry_run.log`, `FreshEconomics.t.sol`, `spoof_v1_waac.json`.
- `evidence/siblings_base_unichain_fresh.json` — fresh Base block 77031102 (20 pools) and Unichain block 67848242 (10 pools) scans.
- **UNVERIFIED:** Base new `PoolDeployed` events after dossier pin not enumerated due public RPC 50k-block log range limit/Etherscan free-tier chain restriction; existing 20 Base pools total tracked ~$0.003 and no material value found. Unichain new pools same limitation; existing 10 pools all ≤1 raw. Panoptic V1.1 Unichain (EX-254) not re-executed here (separate EX, Pyth stale per INDEX); treated as sibling family only. Gas variance live; used pinned basefee 50,746,152 and ETH $1,539.58 for all USD math. Aave/Balancer WETH flash routes fork-tested/ math; no mainnet transaction sent.
