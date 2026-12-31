# Arrowfarm — JIT fee capture via 1h locked-profit stream (spcx-usdg)

**Verdict:** EXTRACTABLE (confidence LOW; timing/keeper gate). **No EX number assigned** — parent assigns.

## Protocol / chain / addresses
- Protocol: Arrowfarm (Liquidity Manager / Farm-Leverage, queue rank 479), DefiLlama TVL ~$54k.
- Chain: Robinhood Chain, chain_id **4663**; pinned fork block **143431531** (hash `0x8e55af66b724a537a3ea563fe29aef59f6107faf45a2f0aa42ffdc11da5c5517`, timestamp 1797867633).
- Exploited vault: `spcx-usdg` vault **0x71B146Ab3824683e0e928d114CCe9CF95BF6CD5f** (ArrowVaultConcLiq, codehash `0x490705fe2af134526d2a08f804c534e11eff8ac2ea4f48aa0e7defb339e462fd`, 13261 bytes).
  - strategy (BeaconProxy): `0x0D86129112Bc7F6193240b668B527Fa520119530`, implementation `0x0B9e902336E3636307879B66Fd5E5F4AEeB50028`.
  - UniswapV3 pool: `0xc61284332117c3FB23A2A56cceFFD07F7aF60029` (SPCX/USDG, fee 500 = 0.05%, tickSpacing 10, maxTickDeviation 10 ticks, twapInterval 120s).
  - tokens: token0 SPCX `0x4a0E65A3EcceC6dBe60AE065F2e7bb85Fae35eEa` (18dp, ~$152.26), token1 USDG `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` (6dp, $1).
- Factory/lineage: VaultFactory `0x086d837E84A59aB0E91861A773c8130ce4265440`; StrategyFactory `0xd626504db63FBe10Ea98a99f52717c5315e9eD46`; RewardPoolFactory `0x06081CDa9270aDd0c9E76925347deFF8927dbfdb`; owner Safe `0xfa1A467D00d6763d3441f18A4abC6A0E1fb10ff2`; deployer/keeper/rebalancer `0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9`.
- Full deployment/lineage table: `research/campaigns/remaining-defi-categories/addresses/arrowfarm.json` (37 vaults, 37 strategies, 36 reward pools, core proxies/impls, 15 codehash clusters).

## Bug
`StrategyPassiveManagerUniswap.harvest(uint256 minNative)` is permissioned to `StrategyFactory.rebalancers` (keeper `0xa7B...`), so only the keeper can trigger it. On harvest, the strategy:
1. claims accumulated pool fees (`fees0/fees1`),
2. swaps 9% of fees to native via ArrowSwapper and sends it to Arrow fee recipient (`arrowFeeConfigurator.getFees` = total `0.09e18`, arrow `1e18`, call 0, strategist 0),
3. keeps the remaining 91% in the strategy as LP profit and sets `totalLocked0/totalLocked1`, which is released linearly over `DURATION = 1 hours` via `lockedProfit()` and subtracted from `balances()`.

Vault shares are priced off `balances()` (net of unharvested fees and still-locked profit). A depositor who enters **before keeper harvest** owns shares when the fees are locked and receives a pro-rata share of the 91% fee stream as it unlocks over the next hour. `depositFee = 20 bps` (0.2%) is far below the pending fee/TVL ratio on low-TVL vaults (`spcx-usdg`: pending fees ~$405.5 vs net vault assets ~$2,063 = 19.7%). After 1h the freed fees are withdrawable; this is a wealth transfer from pre-existing LPs to the JIT depositor.

Why the timing gate matters: attacker cannot call `harvest` (random EOA reverts custom error `0xea8e4eb5` = `NotAuthorized()`), and keeper has not harvested `spcx-usdg` since `lastHarvest=1796340899` (~17.7 days before pinned block). Trigger is the keeper's `harvest(uint256)` tx (front-run if mempool visible, otherwise deposit and hold until next harvest; exit before harvest costs only ~0.2% deposit fee + swap fees + gas).

## Path (unprivileged attacker plus timing trigger)
1. Acquire SPCX with USDG via pool swap (or another venue): 350 USDG -> `2.301088896072407771 SPCX` at block 143431531. Tick moved `-226082 -> -226081`; `isCalm()` stayed `true` (TWAP `-226077`, max deviation `10`).
2. Call `vault.deposit(amount0=2301088896072407771, amount1=0, minShares=0)`:
   - Vault is USDG-heavy (`balances()` = 0.272955884676803472 SPCX + 2021.249004 USDG), so single-sided token0 deposit is accepted.
   - Attacker gets `351,723,075` shares; feeRecipient receives `704,856` fee shares; `totalSupply` becomes `2,431,426,461`; attacker share fraction **14.46% (1446 bps)**.
3. Keeper `0xa7B...` calls `strategy.harvest(0)` (in PoC: `vm.prank(KEEPER)` model change). Pending fees were `fees0=1,424,516,335,406,607,818` SPCX + `fees1=188,586,344` USDG (~$405.5). After 9% Arrow fee, harvest locks `totalLocked0=1,341,201,639,533,820,069` SPCX + `totalLocked1=178,307,390` USDG (~$382.4) for LPs.
4. Wait `3601s` (> `DURATION=1h`); `lockedProfit()` decays to `(0,0)`. Vault `balances()` rise to `3,912,045,742,291,948,688` SPCX + `2,200,042,978` USDG.
5. Call `vault.withdrawAll(0,0)`: burns all attacker shares; receives `565,905,150,778,722,951` SPCX + `24,968,251,813` USDG. Sell SPCX back into pool for `85,992,821` USDG.
6. Final USDG `25,054,244,634` vs initial `25,000,000,000`; **net profit = 54,244,634 raw = $54.244634** after deposit fee, both 0.05% pool swap fees and price impact. Gas used `3,713,166`; at 20,044,000 wei gas price (~$0.22 at ETH ~$3,000) net remains ~$54.0.

## Before / after state (spcx-usdg, block 143431531)
| item | before | after deposit | after harvest | after 3601s + withdraw |
|---|---|---|---|---|
| totalSupply (shares) | 2,078,998,530 | 2,431,426,461 | 2,431,426,461 | decreases by attacker burn; attacker shares 0 |
| vault net SPCX (balances) | 272,955,884,676,803,472 | 2,570,844,102,758,128,619 after deposit+harvest | 2,570,844,102,758,128,619 | 3,912,045,742,291,948,688 |
| vault net USDG (balances) | 2,021,249,004 | 2,021,249,004 | 2,021,735,588 | 2,200,042,978 |
| strategy fees0 SPCX | 1,424,516,335,406,607,818 | collected into deposit | 0 | 0 |
| strategy fees1 USDG | 188,586,344 | collected | 0 | 0 |
| totalLocked0 / lockedProfit0 | 0 / 0 | 0 / 0 | 1,341,201,639,533,820,069 / 1,341,201,639,533,820,069 | 1,341,201,639,533,820,069 / 0 |
| totalLocked1 / lockedProfit1 | 0 / 0 | 0 / 0 | 178,307,390 / 178,307,390 | 178,307,390 / 0 |
| attacker shares | 0 | 351,723,075 | 351,723,075 | 0 |
| attacker USDG (raw) | 25,000,000,000 | 24,650,000,000 | 24,650,000,000 | 25,054,244,634 after SPCX sale |

Notes: exact vault net token0 before deposit is `272955884676803472`; after deposit/withdraw values in log are recorded in `work/arrowfarm/evidence/jit_spcx.log`. Locked values are `fee0/fee1` after 9% fee to Arrow fee recipient (observed `totalLocked`).

## Economics
- Pending fees at pin: `1.424516335 SPCX` ($216.9 at $152.26) + `188.586344 USDG` = **~$405.5**.
- Arrow protocol fee 9% -> LP fee stream ≈ 91% × $405.5 ≈ **$382.4** (observed locked values ~$382.4).
- Attacker share 14.46% × $382.4 ≈ **$55.3**, less 0.2% deposit fee (~$0.70) + pool swap fees/price impact (~$0.35) + gas (~$0.22) = **+$54.24** observed.
- Capital lockup: ~$350 of SPCX for 1h after harvest; at 10% APR 1h opportunity cost ~$0.004. If keeper never harvests and attacker exits, downside ≈ deposit fee + swap fees + gas ≈ **$1.27**.
- Scaling: optimal model with vault value V≈$2,063, fees F≈$369 LP share, deposit fee c=0.002 gives optimal deposit D≈sqrt(FV/c)-V ≈ $18.4k and gross JIT profit ≈ (sqrt(F)-sqrt(cV))^2 ≈ $327 (before acquisition costs). Immediate acquisition of >~$3.5k SPCX in the same pool moves tick >10 and fails calm; larger accumulation requires other SPCX liquidity or waiting 120s TWAP updates. Tested and realized size: 2.301 SPCX ($350) -> $54.24 net.
- Secondary same-family observation: `ramses-usdg-pltr` vault `0x7A6499D9da0AB86e17B16Daa0C4Cc75D1cD32C79` (strategy `0x1D52Eb70B9B37ddb39D9eD29B0331bdA0de7394d`, keeper-only harvest, lastHarvest=0) with 0.391485 PLTR deposit -> 46.22% share -> 1h wait -> net ~**+$2.78** at same block (test `JitFeeCaptureRamses.t.sol`).

## PoC / reproduction
- Test: `research/campaigns/remaining-defi-categories/waves/wave_10/work/arrowfarm/fuzz/test/JitFeeCapture.t.sol`
- Log: `research/campaigns/remaining-defi-categories/waves/wave_10/work/arrowfarm/evidence/jit_spcx.log`
- Command:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_10/work/arrowfarm/fuzz
  forge test --fork-url https://robinhood.drpc.org --fork-block-number 143431531 \
    --match-path test/JitFeeCapture.t.sol -vv
  ```
- Result: `[PASS] testJitSpcx()` gas 3,713,166; logs show `net USDG raw profit: 54244634` (`net USDG: 54`). Blockreq public RPC only serves recent 1024 blocks; drpc was used to pin archive block 143431531.
- Supporting tests in same folder: `JitFeeCaptureRamses.t.sol` (secondary family), `VaultManip.t.sol` (spot manipulation round-trip net loss), `StakingFork.t.sol` / `StakingSeq.t.sol` / `ChefFork.t.sol` (authority/accounting checks).

## Risks / caveats
1. **Keeper timing gate:** `harvest(uint256)` is not permissionless; it reverts `NotAuthorized()` unless caller is in `StrategyFactory.rebalancers` (only keeper `0xa7B...` confirmed true). PoC uses `vm.prank(KEEPER)` for harvest. Real attacker must front-run keeper harvest (if mempool observable) or deposit and hold shares until the next keeper harvest. Keeper last harvested ~17.7 days before pin across vaults, so timing is genuinely uncertain; this is why confidence is LOW and the gate is explicit. Downside if exit before harvest is small (~$1.27).
2. **1h price exposure:** after harvest attacker must hold vault shares 1h while locked profit unlocks; SPCX/USDG price/IL risk applies to ~$350 (can hedge or use small size). If the attacker withdraws earlier they get only the unlocked fraction; if another harvest occurs during the hour new fees relock.
3. **Single-sided acquisition/calm band:** spcx pool `maxTickDeviation=10`; buying 350 USDG moved tick by 1. Larger size requires sourcing SPCX elsewhere or waiting for TWAP to follow.
4. **Unverified newer sources:** new `ArrowChef`/`ArrowStakingVault`/ramses/fables/morpho strategy sources are unverified (IPFS metadata gateways blocked); deployed bytecode was decompiled and fork-tested. `spcx-usdg` strategy ABI confirmed from frontend; `harvest(uint256)` selector/authority tested by `cast call` and fork run. Vault deposit/withdraw/harvest logic was exercised on fork; accounting matches previews.
5. **Gas/price assumptions:** net is reported in USDG; ETH gas estimate assumes ETH ~$3,000 and gas price 20,044,000 wei at pin; even 100× gas leaves >$30 net.

## Suggested mitigation
- Snapshot/allocate pending fees to shares existing before the harvest window (e.g., distribute fees only to shares held at last harvest, or accrue fees continuously to share index), or
- Size deposit fee/lockup so a 1h depositor cannot capture historical fees (e.g., deposit fee > pending fee/TVL for low-TVL vaults, or longer withdrawal cooldown than profit unlock), and/or
- Restrict/sync vault deposits with keeper harvest such that pending fees are claimed before deposit without being distributed to the new depositor (claim pending fees to pre-harvest LPs outside the 1h locked stream or set harvest fee duration shorter than required deposit lock).
