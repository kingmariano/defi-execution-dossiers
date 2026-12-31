# EX-11 — Easedefi.org (Ease / Armor) — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:22:35Z / block 26682321 (Ethereum, chain id 1)
**Dossier:** `extractables/conditional/EX-11-easedefi.org-stnxm-lp-nav-gap.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The stNXM vault still owns its Uniswap V3 `wNXM/stNXM` LP NFT and still excludes the LP's virtual stNXM from `totalSupply()`. At live block 26682321 the pool spot/TWAP is **0.950471159306118571 wNXM/stNXM** while vault NAV is **0.963246442798097978 wNXM/stNXM** (1.326% discount); hash-for-hash code and all vault/pool accounting values are unchanged from dossier block 26676200.

An external attacker starting from ETH can capture at most **+0.0025286 WETH after gas ($3.75)**, or **$3.42 after 2-day opportunity cost**, using the best tested route (0.8 WETH into the Uniswap V3 0.3% wNXM/WETH pool, capital **$1,186.19**). Within the $500 budget the net is only **~$2.20–$2.37**. The 2-day `withdrawDelay=172800` locks capital and cannot be flashloaned atomically. The dossier's holder-only maximum (50 wNXM already held) is +0.307259 wNXM gross / **~$13.07 net**, but requires ~$2,256 of pre-existing inventory; buying 50 wNXM through on-chain DEX liquidity consumes that profit via slippage.

**NO-GO** because the accessible all-in net is below $5, the optimum needs >$500, and the only >$5 route is holder-only with ~$2.3k inventory plus a 2-day owner-pausable lock. The complete guarded broadcast package (dry-run default) is in `broadcast/`.

## 1. Dossier re-derivation against live state

- **Chain / pinned blocks:** Ethereum mainnet, chain id 1. Live pin **26682321** (`0xfe24644939aa54509bc70218e9d8e5c9ada95addb50dd50df2c828074f27e1e5`, timestamp `0x6b29c2cb` = **2026-12-22T00:22:35Z**, baseFeePerGas `0x3b20e8b` = **62,000,779 wei = 0.062000779 gwei**, gasLimit 60,000,000). Dossier pin 26676200 (`0xdb3fe59182cca67c3379e49e33b4719dc1441b36699f8c2864c7265cc7baeb6e`, timestamp 2026-12-21T03:54:35Z, baseFeePerGas 42,293,776 wei).
- **Deployed code (eth_getCode + keccak, identical at blocks 26676200 and 26682321):**
  - stNXM proxy `0x5B423e07dFBA087D72840851F63A51CBe1967CdA`: 810 B, keccak `0x845aa72614562e90b027b65f330736ac02a9fc2b06c7f12f4b06f40a52db1ce0`; implementation `0xAAf02d93686107CE2793b90f33C86bdA2Ea9E5f3`: 22,836 B, `0x70e264cded817fba91a7f93d64cbc3bad2716a406acb5a193a5b9e756f2c1165` (verified source: `evidence/StNXM_impl_verified.sol`, solc `0.8.26`, optimizer on).
  - StNxmOracle `0x3ce04FFcFa90653e932578345e70905D4768112C`: 1,200 B, `0xe317dd06870f0f3903cf8ca98f173ba7b5bf3c33f9f4070ae6ba4300df1898da`.
  - stNXM/wNXM V3 pool `0xfD5bAEBc1b49b870BA8BCFC11c1F4e085C4B2Fbc`: 22,142 B, `0x2e79030a58d6e0ab368556c82aa11ba1a6b2d989f6d8e556cb9efd726cc07f1c`; wNXM/WETH V2 pair `0x23bFf8ca20AAc06EFDf23cEe3B8ae296A30Dfd27`: `0x5b83bdbcc56b2e630f2807bbadd2b0c21619108066b92a58de081261089e9ce5`; NPM `0xC36442b4a4522E871399CD717aBDD847Ab11FE88`: `0x692e658b31cbe3407682854806658d315d61a58c7e4933a2f91d383dc00736c6`; wNXM `0x0d438F3b5175Bebc262bF23753C1E53d03432bDE`: `0x3b567245e8c181b11c458497a6fcb3d46b5d19a78a457bcf6eafdce564c70ee1` (`evidence/code_hashes.json`).
- **Exact bug path in deployed source:**
  - `totalSupply()` = `super.totalSupply() - dexBalances().virtualShares`.
  - `totalAssets()` = `stakedNxm() + unstakedNxm() - adminFees`; `unstakedNxm()` includes `wNxm.balanceOf(this) + nxm.balanceOf(this) + dexBalances().assetsAmount + morphoBalance()`.
  - `dexBalances()` calls `OracleLibrary.consult(dex, 1800)` and `PositionValue.total(nfp, 1179242, sqrtRatio)`; for the vault's LP it counts the wNXM side (`assetsAmount`) and excludes the stNXM side (`sharesAmount`) from supply.
  - Buying stNXM from the vault's LP removes virtual stNXM (increasing `totalSupply()`), while the vault receives only wNXM at the **pool TWAP**, not `NAV = convertToAssets(1e18)`. `redeem(shares, receiver, owner)` moves shares to the vault and records `withdrawals[owner]` with `requestTime = block.timestamp`; after `withdrawDelay`, `withdrawFinalize(user)` burns pending shares and pays `_convertToAssets(shares, Floor)` at current NAV via `wNxm.transfer`. There is no check that LP price ≥ NAV; the swap/redeem paths are unprivileged while `paused=false`. Owner-only functions (`togglePause`, `changeWithdrawDelay`, `changeAdminPercent`, `changeBeneficiary`, `rescueToken` excluding wNXM/NXM/stNXM) revert for an attacker.
- **Live state read (raw in `evidence/live_state_26682321.json`):**
  - `asset()=wNXM`; `owner()=beneficiary()=0x47898746B627B73EB781d834e0F2Ac98d62763a6`; `adminPercent()=200`; `withdrawDelay()=172800`; `paused()=false`.
  - `totalAssets()=129905889979964024470385` (129,905.889979964024470385 wNXM); `totalSupply()=134862569128836170334441` (134,862.569128836170334441 stNXM); `convertToAssets(1e18)=963246442798097978`; `convertToShares(1e18)=1038155923104307564`.
  - `stakedNxm()=111399.322784126896881313`; `unstakedNxm()=18512.927540371361657553` (= 11,196.901313877306516814 wNXM balance + 7,311.916093361868479216 dex assets + 4.110133132186661523 Morpho); `adminFees()=6.360344534234068481`; `morphoBalance()=4.110133132186661523`; `pending()=10.926716429330824558` stNXM.
  - `dexBalances()=(7311.916093361868479216, 7692.930195189630199513)` exactly as at dossier pin.
  - Pool `0xfD5b...`: token0=wNXM, token1=stNXM, fee=500, `liquidity()=7500090000000000000405`, `slot0.sqrtPriceX96=81269851096785595113244677322`, `tick=508`; `observe([1800,0])` tickCumulatives `16262384016 → 16263298416` (avg tick 50.8 = 0.950471... wNXM/stNXM); oracle `price()=950471159306118571000000000000000000` (1e36-scaled).
  - NFT `1179242` owner = stNXM proxy; pool holds 7,693.982172703431006779 stNXM.
  - wNXM/WETH V2 pair reserves `2074631229515093661598 wNXM / 63137088001051026361 WETH`; wNXM/WETH V3 0.3% pool `0xC02D0f...` liquidity `558257610511928665455`, balances 105.716360141026344109 wNXM / 258.921554017371325235 WETH, tick -34916, implied 0.030459 WETH/wNXM.
  - Prices at 1797899055Z: ETH **$1,482.7391992**; on-chain V2 implied wNXM **$45.1241**; V3 0.3% implied **$45.1628**; CoinGecko/DefiLlama wNXM **$47.7848** (~5.8% above on-chain exit; not relied on).
- **What changed since dossier / difference table:**

| Item | Dossier claim @ 26676200 | Live observation @ 26682321 | Difference |
|---|---:|---:|---|
| Code hashes (7 contracts) | listed in dossier | identical | none |
| NAV / totalAssets / totalSupply | 0.963246442798097978 / 129905.88998... / 134862.56912... | identical | none |
| Pool TWAP / spot / liquidity / tick | 0.950471159306118571 / 7,500,090,000,000,000,000,405 / 508 | identical | none |
| `paused` / `withdrawDelay` / `adminPercent` | false / 172800 / 200 | identical | none |
| V2 wNXM/WETH reserves | 2,082.16 wNXM / 62.854 WETH (approx) | 2,074.631229515093661598 / 63.137088001051026361 | ~0.36% / ~0.45% drift |
| Basefee | 42,293,776 wei | 62,000,779 wei | 1.47× higher (still ultra-low) |
| V2 full roundtrip optimum | ~30 wNXM desired out; +0.002580 WETH gross, +0.002487 WETH after gas | +0.002601232 WETH gross, +0.002465198 WETH after gas | +$3.66 after gas vs dossier ~$3.75 |
| Full WETH roundtrip note | dossier optimum 30 wNXM; after optimal buy pool reaches NAV | 30 wNXM loop 1 +0.266552 wNXM, loop 2 +0.020321 wNXM, loop 3 -0.222861 wNXM at fixed 30 | dossier's "reaches NAV after optimal buy" is slightly overstated; next small loop still profitable; total bounded ~0.304 wNXM |
| Holder-only max (50 wNXM in) | +0.307259 wNXM gross (~$13.8–14.0) | +0.307259009739611103 wNXM gross; net $13.07 after gas + 2-day 5% opp at $45.12/wNXM | confirmed; on-chain value slightly lower than CoinGecko |
| Best external route | dossier used V2 pair only ($3.75 after gas @ pinned low basefee) | V3 0.3% venue at 0.8 WETH: gross +0.002671064 WETH, after gas +0.002528604 WETH ($3.75), after 2d opp $3.42 | dossier submitted V2 route; V3 0.3% is marginally better |
- **Still present / reachable?** Yes: deployed code unchanged, vault unpaused, LP NFT still owned, discount 1.326% persists at live block, both `redeem`/`withdrawFinalize` and both pools are permissionless. No evidence of prior extraction: vault/pool state values are identical to dossier pin (none of the virtual-share accounting or pool price moved). `stNXM` is a proxy with EIP-1967-like proxy bytecode (810 B); storage slot query returned zero for standard EIP-1967 implementation slot, so implementation routing is custom — live implementation bytecode matches dossier pinned hash; owner/upgrade authority not fully re-derived (see residual caveat).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Treasury chain = target chain = Ethereum mainnet (chain id 1).**
- **ETH → chain:** none required; fund with native ETH on Ethereum. Asset ETH, fee **$0**, time **instant**, minimum **any**, bridge risk **none**. Fallback if capital originates on another chain: bridge to Ethereum via native rollup bridge / Across / Stargate (not needed, not priced into this net).
- **Chain → ETH:** proceeds are **WETH on Ethereum**; unwrap via `WETH.withdraw(amount)` at `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` (gas only ~21k–50k gas, instant, min any). No bridge. Fallback exit of wNXM if holding wNXM: Uniswap V3 0.3% `0xC02D...` or V2 pair `0x23bF...`; CEX route **UNVERIFIED**.
- **Gas-token acquisition:** native ETH is both treasury and gas token; **$0**, no swap/bridge required; included in net via measured gas costs.
- **Exit liquidity checks (block 26682321, `evidence/exit_and_bridge_checks.json`):** V2 pair ~$93.6k/side; V3 0.3% pool ~$388k balances; V3 0.05% pool active liquidity 0 (dust only); V3 1% pool ~$790 total (shallow); Sushi V2 pair ~$126 total. Two viable exit venues, both shallow relative to 50 wNXM (~$2.26k), which is why acquisition/sale slippage caps external profit.
- **Net repatriated value after all costs (best external route, 0.8 WETH in):** gross **+0.002671064 WETH ($3.96)**; gas 2,297,714 gas × 62,000,779 wei = **0.000142460 WETH ($0.211)**; after gas **+0.002528604 WETH ($3.75)**; 2-day 5% APY opportunity on $1,186.19 capital = **0.000219178 WETH ($0.325)**; **net $3.42**. V2 route net $3.28. Holder-only 50 wNXM route: +0.307259 wNXM = $13.865 at on-chain $45.124/wNXM; gas 1,899,133 × 62,000,779 = $0.175; opp $0.618; **net $13.07** (no bridge drag).

## 3. Private mempool / front-running

- **Ethereum mainnet (EVM):** use **Flashbots Protect** `REDACTED` (preferred; no API key) or **MEV Blocker** `https://rpc.mevblocker.io`, set as `RPC_URL` for `./run.sh --broadcast`; or submit a signed bundle via `eth_sendBundle` to `https://relay.flashbots.net` / bloXroute protected endpoint. Exact guarded command: `RPC_URL=REDACTED CONFIRM_BROADCAST=YES_BROADCAST_EX11 ./run.sh --broadcast --stage request` (Stage B similarly with `--stage finalize`).
- **Order requirements:** Stage A is a multi-call sequence (wrap, approve, V3 buy, V3 buy, redeem); submit as one transaction via a helper/atomic batch if possible, otherwise private RPC sequentially. Flashbots Protect does not guarantee bundle inclusion; for atomic bundle use `eth_sendBundle` with target block and no public relay. Stage A and Stage B are separated by **2 days** and cannot be in one bundle; Stage B `withdrawFinalize(sender)` is permissionless but always pays `sender`, so front-running it does not steal proceeds; still submit the final wNXM→WETH sale privately.
- **Copycat / front-run analysis:** the pending V3 swap is economically visible if public: a searcher can buy stNXM first (or sandwich the wNXM/WETH leg) and take the ~1.3% NAV discount; the edge is only ~$3.4 external / ~$13 holder-only, so one sandwich or priority escalation erases it. Private mempool is mandatory. Public mempool submission risks value extraction by MEV bots and a copycat at the same block.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset (WETH/wNXM):** **impossible**. Any path buys stNXM and must call `redeem` then wait `withdrawDelay=172800` s before `withdrawFinalize`; repayment cannot occur inside the same transaction or block. A flashloan must be repaid atomically (Aave V3 `flashLoanSimple` premium 5 bps; Balancer V2 0; Uni V3 pool flash 0.05% target pool / 0.3% wNXM/WETH pool).
- **Exact fee math if it were atomic:** Aave V3 0.8 WETH flashloan fee = 0.8 × 0.0005 = **0.0004 WETH ($0.593)**; 30 wNXM V2 route 0.929171 WETH fee = **0.0004646 WETH ($0.689)**; Balancer V2 0 fee; Uni V3 0.8 WETH at 0.3% = 0.0024 WETH ($3.56) which alone exceeds gross ~$3.96. Regardless, repayment in 2 days is not allowed.
- **Acquisition-only flashloan:** impossible to repay: flash-buying wNXM/stNXM leaves the borrowed asset converted into a 2-day-locked redemption claim. No same-tx unwind.
- **LP/receipt token flashloan:** stNXM receipt shares exist, but no verified flashloan venue for stNXM; even if borrowed, `redeem`/finalize delay prevents atomic return of the receipt or wNXM. **UNVERIFIED** whether any third-party stNXM market exists; none found in core discovery.
- **Flashloan + collateralized loop:** Morpho Blue market id `0x8126619a27fb94ca660e86b9efd4c068545c652a677b2f2423b93ed4d7940042` (loanToken wNXM, collateral stNXM, LLTV 62.5%) has `totalSupplyAssets=4.198830991258554802 wNXM`, `totalBorrowAssets=0`; stNXM vault supplies all 4.2 wNXM (`evidence/morpho_market_26682321.json`). Maximum borrowable ~4.2 wNXM (~$190) is insufficient for the 30–50 wNXM route, and borrowing still leaves the 2-day NAV/pause risk. Not a viable loop.
- **Non-atomic substitute:** best is own capital (WETH) held for the 2-day delay; **no flashloan**. `flashloan_feasible=false`, `flashloan_fee_usd=0` in the approved path.
- **Verdict:** flashloan **impossible** (2-day delay is a hard temporal lock; atomic repayment cannot be satisfied). Capital is not dust, so it must be sourced and locked.

## 5. Minimum capital and loopability

- **All-in minimum for best external route (0.8 WETH in, 100% V3 0.3% pool):**
  - principal **0.8 WETH = $1,186.19**; gas **0.00014246 WETH = $0.211**; bridge **$0**; flashloan fee **$0**; slippage **included in router swaps**; token acquisition **included**; lock **2 days**. All-in minimum **≈ $1,186.40 > $500**, shortfall **$686.40**.
  - V2 optimum (30 wNXM desired out): 0.929171 WETH = **$1,377.63**, gas $0.202, total **~$1,377.8 > $500**, shortfall $877.8.
- **Within $500 budget (V2 test, exact live reserves):** 10 wNXM desired out costs 0.306723391 WETH = **$454.79**; wNXM after redeem 10.116407498; WETH out 0.308426590 → gross **+$2.525**; gas $0.202 → **$2.324**; 2-day opportunity $0.124 → **net $2.20**. 11 wNXM costs $500.51 (just over budget): net after gas+opp **$2.37**. Best within $500 is **≈$2.2–2.4**.
- **Holder-only route:** if attacker already holds 11 wNXM ($496.67 notional), direct V3 buy/redeem gives +0.126528 wNXM = $5.709 gross, gas $0.174, 2-day opp $0.136 → **$5.40 net**; at 50 wNXM ($2,256.2 notional) +0.307259 wNXM → **$13.07 net**. But acquiring 50 wNXM through on-chain pools consumes the spread: V2 full roundtrip at 50 wNXM desired out is +0.000179 WETH gross before gas (≈ -$0.50 all-in after opportunity); V3 split grid at 0.8–1.2 WETH peaks at $3.42 all-in. Minimum capital for holder max is **$2,256.20 > $500**.
- **Loopability:** **loopable only across successive 2-day epochs**, not atomically. Binding constraint: `withdrawDelay=172800` (each loop locks capital 2 days) and pool price vs NAV exhaustion. Evidence (block 26682321, 30 wNXM fixed cycles): loop 1 **+0.266551987845909915 wNXM**, loop 2 **+0.020321160038869839 wNXM**, loop 3 **-0.222861328557600718 wNXM** (stop; price above NAV). Maximum positive gross across loops is bounded by the ~0.304 wNXM gap; a well-sized 2-loop path captures ~0.287 wNXM gross (~$12.95 on-chain) for holder inventory, but external capital pays acquisition/sale slippage per cycle, and every loop adds 2 days of pause/NAV risk. Stop condition: `oracle.price()/1e18 >= convertToAssets(1e18)` (or simulated expected net ≤ gas).

## 6. Maximum profit and siblings

- **Optimized external max at live state (block 26682321):** grid-tested 0.6–1.2 WETH × 0/25/50/75/100% V2 vs V3 0.3% (`evidence/fork_split_venue_optimization_26682321.log`) and V3 0.3% sizes (`fork_full_roundtrip_v3_26682321.log`): best **0.8 WETH in, 100% V3 0.3% venue** → gross **+0.002671064 WETH**, gas **0.000142460 WETH**, **net after gas $3.75**, **after 2-day opportunity $3.42**. V2 best 30 wNXM: gross +0.002601232 WETH, gas 0.000136034, net $3.66 after gas, $3.28 all-in. No tested split beats all-V3 at 0.8 WETH; all in <$5.
- **Maximum extractable with pre-existing holder inventory:** 50 wNXM in → **+0.307259009739611103 wNXM** gross; gas 1,899,133 × 62,000,779 wei = 0.000117748 WETH ($0.175); 2-day opportunity $0.618; **net $13.07** (on-chain $45.124/wNXM; at CoinGecko $47.78 would be $14.68 before costs / ~$13.87 net, but $47.78 is not verified realizable on-chain).
- **Arithmetic:** NAV = 129,905.889979964024470385 / 134,862.569128836170334441 = 0.963246442798097978. Discount = 0.963246442798097978 − 0.950471159306118571 = 0.012775283491979407 (1.32627%). Constant-product/LP virtual balance cap ≈ 0.304 wNXM = **$13.72** gross at on-chain price. Exact V3 router test at 0.8 WETH: gross +0.002671064 WETH = $3.96; gas $0.211; opp 0.8×0.05×2/365 = 0.000219178 WETH = $0.325; net = **$3.42**.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity (block 26682321) | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| stNXM vault + protocol-owned V3 LP (main target) | Ethereum | `0x5B423e07dFBA087D72840851F63A51CBe1967CdA` / NFT `1179242` | totalAssets 129,905.89 wNXM (~$5.86M); virtual LP 7,311.92 wNXM + 7,692.93 stNXM | external net **$3.42**; holder net $13.07; gross gap cap ~$13.72 | live, vulnerable; code/state unchanged; `live_state_26682321.json` |
| stNXM/wNXM V3 pool fee=500 | Ethereum | `0xfD5bAEBc1b49b870BA8BCFC11c1F4e085C4B2Fbc` | liquidity 7,500,090,000,000,000,000,405; virtual reserves ~7.3k/7.7k | same as above | target venue |
| wNXM/WETH V3 0.3% pool (exit) | Ethereum | `0xC02D0fA00C0bEC48186026c71da2E54Ebf680139` | 105.72 wNXM + 258.92 WETH (~$388k); tick -34916 | best buy/sell venue; slippage incorporated | healthy; not a bug sibling |
| wNXM/WETH Uniswap V2 pair (exit) | Ethereum | `0x23bFf8ca20AAc06EFDf23cEe3B8ae296A30Dfd27` | 2,074.63 wNXM + 63.137 WETH (~$93.6k/side) | alternative exit; used in dossier | healthy |
| wNXM/WETH V3 0.05% / 1% pools | Ethereum | `0x05D1dB99...` / `0x058D79a4...` | 0 active liquidity / ~$790 total | negligible | checked via factory getPool; no extra depth |
| Sushi V2 wNXM/WETH | Ethereum | `0xFcff3b04C499A57778ae2CF05584ab24278A7FCb` | 1.832 wNXM + 0.0553 WETH (~$126) | negligible | shallow |
| arNXM/stNXM TokenSwap | Ethereum | `0x40dDe0A2589268C84A854eB733D90d9fE96ddD2C` | stNXM reserve 12,451.789185974462746360 vs non-DEAD arNXM 12,966.914166926112328768 × fixed rate 0.96027389592 (dust 840,083,649,635 wei) | $0 (no discount; fixed rate fully reserved) | checked; not sibling |
| Other stNXM deployments / cross-chain | Ethereum / any | only active stNXM at `0x5B42...`; `stNXM2` old address `totalSupply()` reverts | n/a | $0 | Ease/Armor discovery was Ethereum-only; no other active stNXM LP |
- **What caps total:** constant-product virtual LP depth (7,311.92 wNXM / 7,692.93 virtual stNXM) caps gross at ~0.304 wNXM; exit venue depth (V2/V3) consumes slippage on acquisition/sale; 2-day lock/owner pause; no legal/bridge cap (already Ethereum).
- **Overlap check:** grep of `extractables/` found no other dossier covering Easedefi/stNXM/wNXM/arNXM; nearest first-depositor/NAV findings (EX-07, EX-29, EX-52, EX-74) are different protocols/chains. No duplicate in prior reports.

## 7. Timing, locks and maturity

- **Gate:** state condition — pool TWAP/spot (0.950471 wNXM/stNXM) < vault NAV (0.963246 wNXM/stNXM), with vault owning LP NFT 1179242. No future epoch/oracle/report gate; anyone can swap and request redeem now. The opportunity can disappear at any block if arbitrage/owner rebalance moves pool to/above NAV. Trigger cannot be profitably manufactured if gone: `deposit + sell stNXM + redeem` is ≤0 (`fork_negative_controls_26682321.log`), and a large fixed 30 wNXM third loop loses −0.222861 wNXM.
- **Best window:** now at ultra-low basefee (~0.062 gwei); break-even basefee for 30 wNXM V2 route is **~1.186 gwei** (gross 0.002601 WETH / 2,194,072 gas). At basefee ≥ ~1.2 gwei the path is gas-negative; at 5 gwei gas alone costs ~$16.3 vs gross ~$3.9.
- **Lock >24h:** `withdrawDelay = 172800 s = 2.0 days`. Exact maturity from live state/T0 = **2026-12-22T00:22:35Z** → ready **2026-12-24T00:22:35Z**; finalize must occur by **2026-12-25T00:22:35Z** (requestTime + delay + 1 day); later `withdrawFinalize` returns stNXM shares instead of wNXM. Ways to shorten/bypass: **none** (no secondary market for pending withdrawal claims; owner only could `changeWithdrawDelay` but is privileged; cannot be forced; borrowing against pending claim not available). Smaller slice still locks 2 days.
- **Dated calendar (UTC):**
  - **2026-12-22T00:22:35Z (T0):** preflight at block 26682321; if proceeding, wrap/buy wNXM→stNXM, call `redeem` (private mempool), record requestTime.
  - **2026-12-24T00:22:35Z (T0+2d):** earliest `withdrawFinalize`; sell wNXM→WETH, unwrap to ETH (same day); private mempool.
  - **2026-12-25T00:22:35Z (T0+2d+1d):** finalize window expiry; after this shares are returned instead of wNXM.
  - **2026-12-24T00:22:35Z + minutes:** ETH repatriation complete (native Ethereum; no bridge).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner EOA `0x4789...` can `togglePause`, `changeWithdrawDelay`, `changeAdminPercent`, `changeBeneficiary`, or proxy/impl upgrade may pause/change `withdrawFinalize` | L–M | H | Preflight checks `paused=false`, delay==172800, code hashes; monitor owner/impl during 2-day window; abort if changed | Pause during lock traps pending shares until unpause; if paused past expiry finalize returns shares (no profit, gas lost); principal at risk |
| Smart contract: revert/no shares / rounding / unexpected burn | L | M | Fork sim and dry-run; guard min out; send exact size; use tested pool path | Gas loss only on revert; 2-day opportunity cost |
| Oracle / NAV: NAV moves from Nexus staking rewards/claims/slashing/adminFees; TWAP manipulation/illiquidity | M | M | Recompute NAV vs oracle at T0; small size; monitor NAV during 2-day wait; abort if NAV falls toward/under TWAP | Positive edge ~1.3% can invert on slashing/large admin fee or reward/claim changes; 2-day mark-to-market risk |
| Market: wNXM depeg, exit slippage, thin V2/V3 exit liquidity | M | M | Split venue optimization; cap size at 0.8 WETH; use live minOut; keep wNXM fallback | Worst-case loss up to principal ($1,186 external / $2,256 holder) plus slippage; exit may be below $45.12 |
| Execution: gas/basefee spike, RPC failure, nonce/ordering, key handling | M | M | `run.sh` preflight, chain-id check, private mempool, low-gas timing; break-even 1.186 gwei; dry-run default | At >1.2 gwei basefee path is gas-negative; failed tx loses gas; key handling user-side risk (never stored) |
| MEV/front-running: copycats, sandwich of V3/WETH swap, builder censorship | M | H (relative to $3.42 edge) | Flashbots Protect/MEV Blocker/private bundle; atomic request sequence where possible; Stage B permissionless-pays-sender | One public-mempool copycat/sandwich erases all profit; private RPC does not guarantee inclusion |
| Bridge: none (Ethereum → Ethereum); fallback bridge only if capital starts elsewhere | L | L | No bridge in base case; native ETH gas | If forced to bridge, add fees/time/bridge contract risk; not priced here |
| Regulatory/legal: wNXM/NXM classification, jurisdiction, sanctions/allowlist | L | M | Read-only public DEX, no KYC on-chain; user confirms own jurisdiction; small size | Not legal advice; regulatory action could affect wNXM/NXM liquidity/venue access |
| Counterparty: owner EOA / proxy upgrade / Morpho/Uniswap dependency / keeper off-chain | L–M | H | Verified code hashes; private EOA risk acknowledged; no off-chain keeper needed for request; finalize permissionless | Owner EOA can pause; proxy implementation routing custom (standard EIP-1967 slot zero) — upgrade authority UNVERIFIED; worst-case loss = locked principal |
- **Worst-case loss:** external optimum 0.8 WETH in ($1,186.19) + gas ($0.21) + 2-day opportunity ($0.33) = **~$1,186.73** (up to full principal if wNXM/NAV collapses, owner pauses/upgrades, or pool cannot exit); within $500 budget ~$455 principal + gas; holder-only 50 wNXM worst case **~$2,256** inventory at risk + gas. Not only upside; the expected edge is only $3.42–$3.75 on $1,186 (0.29–0.32% gross before opportunity) so downside dominates.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/Ex11Ease.s.sol`, `broadcast/test/Ex11Fork.t.sol`, `broadcast/foundry.toml`, `broadcast/unsigned_tx.json`, vendored `broadcast/lib/forge-std/` (not listed in verdict files).
- **Commands (copy-paste, env names only):**
  - Dry-run/preflight (no key): `cd broadcast && export RPC_URL="https://ethereum-rpc.publicnode.com" && ./run.sh --dry-run --stage request`
  - Fork sim (no key): `./run.sh --fork-sim` (runs `forge test --match-contract Ex11ForkTest` with `FORK_URL=$RPC_URL`, funds local test contract with 10 ETH, full cycle with `vm.warp(withdrawDelay+1)`).
  - Dry-run forge script from sender (no broadcast): `export PRIVATE_KEY=...; ./run.sh --dry-run --stage request`.
  - Broadcast Stage A: `export RPC_URL=REDACTED; export PRIVATE_KEY=...; export CONFIRM_BROADCAST=YES_BROADCAST_EX11; ./run.sh --broadcast --stage request`.
  - Broadcast Stage B (after requestTime+172800, within 1 day): same env, `./run.sh --broadcast --stage finalize`.
  - Or `./submit.sh --stage request` / `./submit.sh --stage finalize` (requires `CONFIRM_BROADCAST=YES_BROADCAST_EX11`).
- **Env vars:** `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX11_STAGE` (`request|finalize`), `EX11_WETH_IN` (default 0.8 ether; guard range (0,2 ether]), `EX11_MIN_WNXM_OUT` (default 1), `EX11_MIN_WETH_OUT` (default 1), `FORK_URL` (test only). No keys/secrets in any file.
- **Preflight checks:** chain-id 1; `paused()==false`; `withdrawDelay()==172800`; `convertToAssets(1e18) > oracle.price()/1e18` and discount ≥ `0.01e18`; stage finalize pending request ready/not expired; sender ETH balance > WETH_IN + gas (broadcast seed); script guards WETH_IN range, output min, withdraw request recorded. **Abort conditions** listed in `broadcast/README.md`; additionally recommended abort when expected net <$5 (this NO-GO) or basefee >1.2 gwei.
- **Expected output:** dry-run preflight logs `NAV=963246442798097978`, `TWAP=950471159306118571`, `discount=12775283491979407`, paused false, delay 172800; fork sim logs `net ETH wei ~2671064427660142` at block ~26682483 (gross before gas; after gas ~0.002529 WETH ≈$3.75; all-in $3.42); broadcast dry-run forge script logs the same plus negotiated amounts (no tx sent).
- **Simulation/fork evidence:** `evidence/broadcast_dryrun_preflight.log`, `evidence/broadcast_forksim.log`, `evidence/fork_*.log`.
- **Private-mempool submission command:** `RPC_URL=REDACTED CONFIRM_BROADCAST=YES_BROADCAST_EX11 PRIVATE_KEY=... ./run.sh --broadcast --stage request` (or `https://rpc.mevblocker.io`; bundle via `eth_sendBundle` to `https://relay.flashbots.net` if atomic bundle needed).
- **Rollback/exit plan:** if Stage A partially lands, hold tokens or redeem/sell later; if redeem request lands, do not repeat, wait 2 days and `withdrawFinalize(sender)` within 1 day (permissionless, pays sender); if paused past expiry, shares return and can be sold/re-requested; if finalize lands but sell fails, hold/approve/sell wNXM via V3/V2; unwrap WETH separately; failed tx loses only gas.

## 10. Verdict and reasoning

- **NO-GO · category `no_go` · confidence HIGH.**
- **Decisive numbers:** live discount 1.326% (NAV 0.963246 vs TWAP 0.950471); best external all-in net at block 26682321 = **$3.42** (gross $3.96, gas $0.211, 2-day opportunity $0.325) on **$1,186.19** capital; optimum V2 net $3.28; within $500 budget net **$2.20–$2.37**; holder-only max **$13.07** requires ~**$2,256.20** pre-existing wNXM inventory and acquiring 50 wNXM via DEX consumes the spread; 2-day `withdrawDelay` locks capital and cannot be flashloaned; owner EOA can pause; worst-case loss up to $1,186 (or $2,256 holder-only) dominates $3–13 expected edge.
- **Why NO-GO:** (1) accessible external net <$5 threshold (even before the 2-day lock), (2) optimum requires >$500 (shortfall $686), (3) holder-only route requires ~$2.3k pre-existing wNXM and is not an ETH-treasury executable path, (4) 2-day discretionary-pause/NAV risk. Dossier's mechanism is correct and fork-reproduced, but its stated "full roundtrip net ~$3.75 after gas" is gross of opportunity cost and at best ~$3.4 all-in; its "after optimal buy pool reaches NAV" is approximate (second small loop still positive, third negative, total bounded ~0.304 wNXM).
- **What would flip to GO:** a user already holding ≥~11–50 wNXM inventory (or an OTC fill at ≤on-chain spot with no slippage) makes the holder route $5.40–$13.07 net on a 2-day maturity (would be `maturity_gated`, or `executable_within_budget` only if inventory is already owned and the campaign treats it as capital-free); or if the NAV/TWAP discount widens enough that external net >$5 within $500 (needs >~2.3× current $2.20 budget net, or deeper exit liquidity lowering slippage), or pool/V3 venue depth increases and gas stays ultra-low. A change in vault implementation/ownership could also invalidate the current state.
- **Residual caveats for parent:** (a) CoinGecko/DefiLlama wNXM $47.78 vs on-chain $45.12 — if a real CEX/OTC exit at $47.78 existed, holder net could be ~$13.9, but CEX liquidity/withdrawal is **UNVERIFIED**; (b) proxy implementation routing is custom (standard EIP-1967 slot zero) and upgrade authority not fully identified — only live implementation bytecode hash matches dossier; owner EOA controls pause/delay/percent/beneficiary; (c) split-venue grid tested 0.6–1.2 WETH × 5 split points; finer splitting cannot plausibly add >$1.5 to reach $5 given pool depth, but is not exhaustively optimized; (d) `stNXM2` old address reverted on reads and was not analyzed as a sibling.

## 11. Evidence index

- `evidence/block_26676200.json`, `evidence/block_26682321.json` — raw `eth_getBlockByNumber` headers (pinned).
- `evidence/live_state_26676200.json`, `evidence/live_state_26682321.json` — raw `eth_call` data/results for all cited vault/pool/oracle/NPM/V2 reads.
- `evidence/code_hashes.json` — code sizes + keccak hashes at both blocks; `evidence/StNXM_impl_verified.sol`, `evidence/StNXM_source_meta.json` — verified source/meta.
- `evidence/calculations.json` — NAV/discount, V2/V3/split economics, budget sizes, holder route, loop bound, break-even basefee.
- `evidence/exit_and_bridge_checks.json`, `evidence/morpho_market_26682321.json` — exit pools, prices, no-bridge Ethereum routes, Morpho borrowable liquidity.
- `evidence/fork_full_roundtrip_v2_26682321.log`, `evidence/fork_full_roundtrip_v3_26682321.log`, `evidence/fork_direct_holder_route_26682321.log`, `evidence/fork_split_venue_optimization_26682321.log`, `evidence/fork_negative_controls_26682321.log` — Foundry fork simulation logs at block 26682321.
- `evidence/broadcast_dryrun_preflight.log`, `evidence/broadcast_forksim.log` — broadcast package dry-run/fork-sim verification logs.
- **UNVERIFIED:** CEX/OTC wNXM $47.78 exit depth/withdrawal; proxy upgrade authority (custom slot); split-venue optimum beyond tested grid; historical `stNXM2` sibling behavior.
