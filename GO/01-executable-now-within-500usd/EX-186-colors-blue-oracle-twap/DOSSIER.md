# Colors — BlueInThbOracle 2-second TWAP reset manipulation drains Treasury BLUE expansion

**Verdict:** EXTRACTABLE — confidence **HIGH**

**Target:** Colors (`colors`, queue rank 1291, Farm / `farm-leverage`)  
**Chain:** Sonic mainnet (chain id 146)  
**Pinned block:** `84535478` (Sonic RPC `https://rpc.soniclabs.com`, block timestamp `1798074156`)  
**Dossier:** `extractables/colors-blue-oracle-twap.md`  
**Harness / reproduction:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/colors/fuzz/test/ColorsOracleExploit.t.sol`  
**Log:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/colors/evidence/exploit.log`

---

## 1. Summary

`BlueInThbOracle` (`0x06666C289c6166Dc2EedAA8dB42C4451aCe78238`) is the oracle used by `Treasury` to price BLUE (the THB-pegged Colors token). It computes a fixed-window (28,800 s / 8 h) Uniswap-V2 TWAP over the wS/BLUE pair `0x962408c1758a9ec73d421e13a5a2b88fe4dab02e`, then multiplies by the wS/THB price derived from the wS/USDC pair `0x6eb32c8db5ff2878acbcb6ca1ec5e301f60884da4` and the THB/USD aggregator `0xeb49064411ed7ae950a6ecc59c99e08cc211c71e`.

`BlueInThbOracle.update()` is **permissionless** once `block.timestamp >= nextEpochPoint` (inherited `Epoch.checkEpoch`). The oracle was stale for ~55 days at the pin (`nextEpochPoint = 1,793,318,400` versus block time `1,798,074,156`). An attacker can therefore:

1. At `B - 1` (one second before the next 8 h boundary `B = 1,798,099,200`), call `BlueInThbOracle.update()` to anchor the cumulative price at the unmanipulated spot. The inherited epoch loop advances the oracle's `lastEpochTime` so the **next** valid update is at `B`.
2. At `B`, buy BLUE from **both** wS/BLUE pools (`0x9624...` DeFive 0.3% fee, and the older `0x1c474...` 0.5% fee pair) to push wS/BLUE spot to ~2.46 in both pools.
3. At `B + 1`, call `Treasury.allocateSeigniorage()`. The internal `BlueInThbOracle.update()` runs at `B + 1`; its elapsed window is only **2 seconds** (`B+1 - (B-1)`), half at the old price and half at the manipulated price. Average wS/BLUE ≈ 1.2423, times THB per wS (`0.826108902`) = **1.026640346139634878 THB/BLUE**, above `priceCeiling = 1.0001e18` and above the 1.024 THB level that saturates the 2.4% max expansion.
4. Treasury mints the maximum `2.4%` of BLUE circulating supply (`9,207.204785894695745804 BLUE`) plus the 1 BLUE/1 GREEN keeper salary. 50% of the expansion (`4,603.602392947347872904 BLUE`) is allocated to Boardroom stakers.
5. Before the snapshot, the attacker stakes RED bought for 55 wS (`721,518.1175875982769414045 RED`). This is ~85.56% of Boardroom's 843,229.2666 RED total supply after staking, so `3,939.121500563330540173 BLUE` accrues to the attacker.
6. Claim and sell the BLUE into both pools, then unwind the RED stake. The attacker ends with more wS than they started with even under immediate-claim option 1 (45% reward burn), after accounting for both pools and both swap fees.

The same transaction sequence works as a 2-second manipulation because `update()` does not enforce a minimum elapsed window beyond the stale epoch boundary; resetting immediately before an epoch boundary shortens the observable TWAP window to two seconds. This is a direct successor of the Harvest/Indexed-style TWAP-reset bug class (`FARM-14` / `U-06`): the oracle is time-weighted, but the epoch boundary is public and resettable by anyone, so the effective window collapses to one block of manipulated reserves.

---

## 2. Addresses and roles (Sonic chain 146, pinned block 84535478)

| Role | Address | Notes |
|---|---|---|
| Treasury proxy | `0xd8C33f436f3f14E424b3c61043c73c3365De20c2` | implementation `0xa588f7806a758d76d64b7f66a3963dea3bec2647`; owner `0xe84573ce...` |
| BlueInThbOracle | `0x06666C289c6166Dc2EedAA8dB42C4451aCe78238` | unverified source; decompiled ABI/source in `work/colors/evidence/blueInThbOracle_{abi,decompiled}.*`; `period=28800`, `nextEpochPoint=1793318400` at pin; `pair=0x9624...`, `sonicPair=0x6eb32...`, `blue=0x11ad...`, aggregator `0xeb4906...` |
| BLUE token | `0x11adA83cDD4771D280457bEeA4Fd130F67F6ECC7` | “Color Blue”, 18 decimals, totalSupply `387,554.178957090504601442` at pin; owner Timelock, operator Treasury |
| GREEN token | `0xd1F4414c66E5e046635A179143820f4CBf0D3D3b` | “Color Green”, 18 decimals, totalSupply `56,804.403513753571448628`; owner Timelock, operator Treasury |
| RED token / Boardroom share | `0xc52A41B03d1E5C68E9873EfFd29fDf71799C5eA0` | “Color Red”, 18 decimals, totalSupply `2,184,095.454160622318646839`; treasury/operator RedRewardPool `0x8252...`; owner Timelock |
| Boardroom proxy | `0x065442DD421D7bC6a1F6a193872882C61d159947` | implementation `0x139eaeAAf2A8066F0e86A00C78f730B87C302682`; totalSupply `121,711.148734281415059485 RED`; rewardLockupEpochs=0, withdrawLockupEpochs=0, immediateClaimSacrificePercent=4500 |
| wS | `0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38` | Wrapped Sonic, 18 decimals |
| wS/BLUE DeFive pair | `0x962408c1758a9ec73d421e13a5a2b88fe4dab02e` | fee 0.3%, reserves at pin `451.917883186140929227 wS / 18,457.468444057110280873 BLUE` |
| wS/BLUE old pair | `0x1c474da2d8642fd606043e38c11ed4d172333a52` | fee 5000 (0.5%), `getAmountOut(uint256,address)`; reserves `222.083171259297914227 wS / 8,852.992361909554581665 BLUE`; use exact `getAmountOut` in PoC |
| wS/RED pair | `0xB98eAa3f57C9C1671c4d7Fa9CBe846bd39dFF71A` | fee 0.3%; reserves `53.789492367308968566 wS / 1,429,279.461805321838370797 RED` |
| wS/USDC pair (oracle THB leg) | `0x6eB32C8dB5Ff2878acbCB6a1Ec5e301F60884dA4` | fee 0.3%; reserves `224,997.413697455398218725 wS / 5,747.799959 USDC (6 decimals)`; gives 0.025546... USDC/wS |
| THB/USD aggregator | `0xeb49064411ed7ae950a6ecc59c99e08cc211c71e` | `latestAnswer=3,092,337` with 8 decimals = 0.03092337 USD per THB, so 1 USD = 32.338 THB; combined THB/wS factor = `0.826108902083376e18` |
| USDC | `0x29219dd400f2Bf60E5a23d13Be72B486d4038894` | 6 decimals |
| `regulationStats` | `0x7476189fFde7Ed8666D41538fC069a78B46670D7` | receives expansion stats (no custody) |
| `daoFund` / collateral / devFund | `0xB19dc0457Cc4f6527505edE1208CAf05fB4c60f1` / `0x5CE15De5abAc7C7B861B455e612a8DF1DAa5697D` / `0x897f7eD4B44884c24C7CE02eD3a53cBa3451ea74` | expansion split 20% / 20% / 10% / 50% Boardroom; collateralPool is an EOA |

Treasury parameters at pin: `epoch=1829`, `lastEpochTime=1793203200`, `nextEpochPoint=1793232000`, `nextEpochLength=28800`, `priceOne=1e18`, `priceCeiling=1.0001e18`, `pegTokenMaxSupplyExpansionPercent(BLUE)=24000` (2.4%), `pegTokenSupplyTarget(BLUE)=2,000,000e18`, `getPegTokenCirculatingSupply(BLUE)=383,633.532745612322741853 BLUE`, `getPegTokenLockedBalance(BLUE)=3,920.646211478181859589 BLUE`, `allocateSeigniorageSalaryGreen=1e18`, `allocateSeigniorageSalaryBlue=1e18`. `getPegTokenPrice(BLUE)` at pin was `0.020226684491031378e18 THB`, far below ceiling.

---

## 3. Before / after state (fork simulation, block 84535478)

### Before manipulation
- Oracle `price1Average` = `1.271296678640049e32` (uq112x112), i.e. `0.024484283126696812 wS/BLUE`; THB per wS = `0.826108902083376e18`; `getPegTokenPrice(BLUE)=0.020226684491031378 THB`.
- BLUE totalSupply = `387,554.178957090504601442`; circulating = `383,633.532745612322741853`.
- Boardroom totalSupply (RED staked) = `121,711.148734281415059485`.
- Attacker starts with `7,000.000000000000000000 wS` (acquired with 7,000 native S in test). No admin/owner role.

### Manipulation and expansion
- Test anchor at `B-1 = 1,798,099,199` (`B = 1,798,099,200`, the next 28800-s boundary after the pin timestamp): `BlueInThbOracle.update()` succeeds for any caller; next update point becomes `B`.
- At `B`:
  - `1,980.565482683416182784 wS` → old pair → `7,956.353729615732215854 BLUE`, post reserves `2,202.648653942714097011 wS / 896.638632293822365811 BLUE`, spot `2.456562292333753864 wS/BLUE`.
  - `4,084.979783017611395072 wS` → new pair → `16,613.950497611048787411 BLUE`, post reserves `4,536.897666203752324299 wS / 1,843.517946446061493462 BLUE`, spot `2.460999999999997281 wS/BLUE`.
  - Total BLUE bought: `24,570.304227226781003265 BLUE`.
  - `55 wS` → RED pair → `721,518.1175875982769414045 RED`, then `Boardroom.stake(...)`. Boardroom totalSupply becomes `843,229.266321879691... RED`; attacker share ≈ 85.56%.
- At `B+1 = 1,798,099,201`: `Treasury.allocateSeigniorage()` called by attacker:
  - Oracle update window elapsed = 2 s; average `price1 = (old 0.024484283 + new 2.460999999)/2 ≈ 1.242742... wS/BLUE`; `consult(BLUE,1e18)` returns `1.026640346139634878 THB/BLUE` (> 1.024).
  - `getPegTokenExpansionRate`/`_allocateSeignioragePegToken` saturate at 2.4%: expanded = `9,207.204785894695745804 BLUE`; plus 1 BLUE salary (`1e18`) => **total BLUE minted `9,208.204785894695745804 BLUE`** (log: `9208204785894695745804`), plus 1 GREEN salary.
  - Treasury epoch advances `1829 -> 1830`; allocation: `4,603.602392947347872904` to Boardroom, 20% DAO (`1,841.440957...`), 20% collateral, 10% dev.
  - Boardroom reward accrued to attacker: `3,939.121500563330540173 BLUE` (log). This is 85.56% of the 4,603.602 BLUE Boardroom allocation.
  - RED totalSupply stays unchanged (Boardroom reward burns BLUE on immediate option; RED stake is later returned).

### Exit and net attacker balance
- Option 1 (`Boardroom.claimReward()`, immediate claim burn 45%): claimed `2,166.516825309831797095 BLUE`; 1,772.604675... BLUE burned from Boardroom reward. Attacker sells all BLUE (`24,570.304227... + 2,166.516825... = 26,736.821052... BLUE`) split across both pools in proportion to wS reserves; receives `6,110.980799707184339156 wS`. RED roundtrip (`requestWithdraw` + next block `finalizeWithdraw` + sell RED to wS/RED pair) recovers `54.836585757451117666 wS`.
  - Initial wS: `7,000.000000000000000000`
  - Final wS: `7,045.272119763607878966`
  - **Net profit (pre-gas): `45.272119763607878966 wS`** (≈ $1.17 at wS ≈ $0.02575; > 45 wS after gas)
- Option 2 (`Boardroom.claimRewardWithOption(2)`, full reward in 14-day escrow, then `claimVestedReward(BLUE)` after 14 days): holds `28,510.425727790111543438 BLUE`; sells across both pools for `6,146.623003241477868780 wS`; RED recovery `54.836585757451117666 wS`; final wS `7,080.914323297901408590`; **net profit `80.914323297901408590 wS`** (≈ $2.08; requires 14-day vesting wait).
- Gas cost is negligible relative to profit on Sonic (55 gwei; whole test gas 3.24M incl. logs and both test calls; a serialized attack ~2.5M gas ≈ 0.14 S ≈ $0.0036; net remains positive by > 45 wS). No flash loan, no admin key, no private privilege.

---

## 4. Root cause / code path

1. **Oracle epoch reset is permissionless and stale at pin.** `BlueInThbOracle` inherits `Epoch` (`period=28800`). `update()` is guarded by `checkEpoch`, which only restricts `pre-epoch` calls to `operator`; when `block.timestamp >= nextEpochPoint`, any address can execute the update. The oracle had not been updated for ~55 days (`lastEpochTime=1,793,289,600`, `nextEpochPoint=1,793,318,400`), so the attacker can choose an update one second before a boundary, after which only one second remains until the next update is allowed.
2. **Manipulable TWAP over the single BLUE pair.** `consult(BLUE,1e18)` uses stored `price1Average` (the average since `lastUpdateTimestamp` divided by elapsed seconds), multiplied by the wS/THB conversion (`0.826108902083376e18` from wS/USDC pair and THB/USD aggregator). With the anchor at `B-1` and the manipulated reserves at `B`, the average at `B+1` spans only `2s`, so one second of manipulated price is half the window. The pair has shallow reserves (`451.9 wS / 18,457 BLUE` and `222.1 wS / 8,853 BLUE`), so ~6,065 wS temporarily lifts both spots to ~2.46 wS/BLUE; a $1–2 temporary price move is enough after multiplying by THB/wS.
3. **Treasury trusts the oracle price without freshness/liquidity/TWAP-length bounds.** `Treasury.getPegTokenPrice(BLUE)` calls `consult`; `_allocateSeignioragePegToken` computes `percentage = twap - priceOne`, caps at `pegTokenMaxSupplyExpansionPercent`, and mints `circulatingSupply * percentage / 1e18` to Treasury; 50% is pulled into Boardroom and distributed pro-rata to RED stakers via snapshot `rewardPerShare`. No minimum observation window or circuit breaker rejects a price that moved from 0.02 to 1.026 THB in 2 seconds.
4. **Boardroom reward is claimable by any staker, including a temporary attacker.** `stake(amount)` takes RED (purchased from the shallow wS/RED pair for 55 wS), sets `epochTimerStart=treasury.epoch()`; after `allocateSeigniorage` increments epoch, `rewardLockupEpochs=0` lets the attacker immediately call `claimReward()` (option 1) or `claimRewardWithOption(2)`; the attacker owns 85.56% of the snapshot because Boardroom had only 121.7k RED staked and the attacker staked 721.5k RED.
5. **Profit is realizable across both BLUE pools.** Both pools are included in the PoC with their exact fee schedules (new pair 0.3%, old pair 0.5% via `getAmountOut`), and BLUE is sold proportionally across them. Even after both-pool round-trip fees and unwinding RED, immediate option 1 ends +45.27 wS.

---

## 5. Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_26/work/colors/fuzz
forge test --fork-url https://rpc.soniclabs.com --fork-block-number 84535478 -vv \
  --match-contract ColorsOracleExploitTest
```

Tests in `test/ColorsOracleExploit.t.sol`:
- `test_optimized_twoPool_twoSecond_option1_net_positive` — PASS; logs above; net +45.272119763607878966 wS.
- `test_optimized_twoPool_twoSecond_option2_net_positive` — PASS; net +80.914323297901408590 wS after 14-day vest.
- `test_control_without_manipulation_no_expansion` — PASS; without price manipulation `allocateSeigniorage` mints only 1 BLUE (salary), confirming the expansion is caused by the manipulated oracle price.

The fork uses pinned block 84535478 and real deployed bytecode/state; `BlueInThbOracle` was identified by decompilation (`work/colors/evidence/blueInThbOracle_abi.json`, `blueInThbOracle_decompiled.sol`) because its source is unverified, and its getters/reads match the call trace (`pair=0x9624...`, `sonicPair=0x6eb32...`, `blue=0x11ad...`, `latestAnswer=3092337`, `decimals=8`). The prototype also confirmed the default non-manipulated call at the pin with `cast call`/fork logs (`Treasury: oracle failed` only when calling `twap` in the same timestamp as anchor; the final PoC avoids that by warping one second per block).

---

## 6. Economics, assumptions, and risks

- **Attacker capital:** 7,000 wS; maximum transient pool spend `6,065.545265701017578... wS` (both BLUE pools) + `55 wS` RED = `6,120.545... wS`. Unwound at end of block sequence; no flash loan needed. A flash-swap implementation could reduce upfront capital further but is unnecessary.
- **Profit:** immediate option 1 +45.272 wS (`~$1.17`); option 2 +80.914 wS (`~$2.08` after 14 days) at wS ≈ `$0.0257493` (DefiLlama, 2026-12-24). Profit scales with repeated attacks each 8 h epoch (Treasury can expand once per epoch; BLUE supply is 387.6k vs 2M target, so the 2.4% cap is reusable) and with larger RED stake, but returns diminish as BLUE supply/price changes and as the RED/Boardroom share grows.
- **Timing requirement:** anchor must be the block immediately before an oracle epoch boundary (`B-1`), manipulation at `B`, and trigger at `B+1` (Sonic ~1 s blocks; if block time differs, adjust to two consecutive timestamps whose delta is small relative to period). The oracle epoch boundary is public and deterministic; no admin key is needed. If another actor calls `BlueInThbOracle.update()` at `B` before the attacker's trigger, the next update opportunity is 8 h later; the attacker should use a private bundle/priority ordering at the boundary. Sonic block ordering/MEV is the main execution risk, not contract authorization.
- **Other market risk:** if a third party sells a large amount of BLUE into either pool during the 1–2 s manipulated window, proceeds are lower; the private-bundle/2-second window minimizes this. The PoC includes both known BLUE pools; other unknown BLUE markets are not in the pinned address set and would only add arbitrage/selling pressure, not improve extraction.
- **No privilege / no mainnet broadcast:** all tests are `eth_call`/Foundry fork simulations at pinned block 84535478; no private keys, mainnet transactions, or fund movements were performed.
- **Design note:** `Treasury.allocateSeigniorage()` itself is permissionless and pays a fixed 1 GREEN + 1 BLUE salary per epoch (backlog ~169 epochs at pin); that is an intentional keeper incentive, not the vulnerability. The extractable finding is the **oracle TWAP reset + 2.4% BLUE expansion** path above. The salary-only path is separately covered by `ColorsSalaryTest` and `test_control_without_manipulation_no_expansion`.

---

## 7. Evidence map

- `waves/wave_26/work/colors/fuzz/test/ColorsOracleExploit.t.sol` — final PoC (both pools, 2-second epoch-boundary manipulation, option 1/2, control).
- `waves/wave_26/work/colors/evidence/exploit.log` — PASS logs with exact balances above.
- `waves/wave_26/work/colors/evidence/blueInThbOracle_decompiled.sol` and `blueInThbOracle_abi.json` — unverified oracle decompilation/ABI (contains `BlueInThbOracle` strings and `sonicPair`/`blue` getters).
- `waves/wave_26/work/colors/evidence/forge_test.log` — 1,000-run `ColorsSalaryTest` fuzz run (salary-only bound/control).
- `waves/wave_26/work/colors/evidence/deployer_creations.tsv`, `codehash_clusters.tsv`, `sources_meta.jsonl`, `sources/`, `src/`, `src_admin/` — full lineage/source evidence for 104 protocol/factory addresses and code-hash clusters.
- `addresses/colors.json` — complete address set (25 value/authority/oracle entries + lineage summary).
