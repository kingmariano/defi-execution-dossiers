# Goose Finance — share-pricing order bug in StrategyGooseEgg (live, extractable)

**Target:** Goose Finance (Farm; BSC; queue rank 336; wave 7 agent 18)
**Verdict:** `EXTRACTABLE` / confidence `HIGH`
**Chains:** BNB Smart Chain (chain id 56)
**Historical incident anchor:** tx `0x86efdf5b45ee833e696be15bddf0b60f6c449f73a45e39edd4838d9ece316223` (block 86181136, 2026-03-12 15:02:31 UTC), exploited for 4,700,818.66 EGG across the anchor + 22 copycat transactions (BlockSec Mar-9–Mar-15 2026 weekly roundup; DefiLlama hacks dataset; l2beat incident dataset). Bug still present and live at the pinned block below.

## Contracts / addresses
- **VaultChef (current):** `0x3F648151f5D591718327aA27d2EE25edF1b435D8` (owner EOA `0x9e40ABb0b3D27B285e8c6c383888285762a649E2`; 288 pools; pool 60 = EGG)
- **StrategyGooseEgg:** `0x09806632AAbc99ae43a8644f336F38f9F559B26B` (pool 60 strategy; verified source `StrategyGooseEgg.sol` solc 0.6.12; owner = VaultChef; admin = `0x9e40..`; paused = false)
- **MasterChef V1:** `0xe70E9185F5ea7Ba3C5d63705784D8563017f2E57`; pool 25 = WEGG, allocPoint 2500 / totalAllocPoint 18600, depositFee 0, `eggPerBlock` = 0.7 EGG; owner = Timelock `0x2ef488DE034567e9B8D312928fD52812A242aB3A`
- **WrappedEgg (WEGG):** `0xB8157e2506238b06f2d1f3030593f3d620B90a16` (1:1 wrapper of EGG, simple deposit/withdraw, no owner)
- **EggToken (EGG):** `0xF952Fc3ca7325Cc27D15885d37117676d25BfdA6` (owner = MasterChef; mint onlyOwner)
- **Pancake EGG-WBNB pair (flash source):** `0xd1B59D11316E87C3a0A069E80F590BA35cD8D8D3` (token0 WBNB, token1 EGG)
- **Pancake EGG-BUSD pair:** `0x19e7cbeCDD23a16Dfa5573dF54d98f7cAaE03019`

## Root cause (code trace)
`StrategyGooseEgg._deposit()` (lines 74–88) prices shares **before** `_farm()`:

```solidity
function _deposit(address _userAddress, uint256 _wantAmt) internal returns (uint256){
    uint256 sharesAdded = _wantAmt;
    if (wantLockedTotal > 0) {
        sharesAdded = _wantAmt.mul(sharesTotal).mul(entranceFeeFactor).div(wantLockedTotal).div(entranceFeeFactorMax);
    }
    sharesTotal = sharesTotal.add(sharesAdded);
    _farm(); // reads FULL EGG balance (deposit + idle harvested rewards) and adds it to wantLockedTotal
    return sharesAdded;
}
```

- `deposit()` transfers `_wantAmt` EGG from VaultChef to the strategy, then `_deposit()` computes shares against `wantLockedTotal`, which excludes (a) any idle EGG already sitting in the strategy, and (b) pending EGG rewards that MasterChef pays to the strategy inside `_farm()` (the `IGooseMasterChef(gooseChef).deposit(pid, wantAmt)` call triggers MasterChef `updatePool` and `safeEggTransfer(msg.sender, pending)`). `_farm()` then wraps **all** EGG balance (deposit + idle + newly harvested rewards) and adds it to `wantLockedTotal`, raising the share price after the depositor already received over-priced shares.
- `_withdraw()` calls `MasterChef.withdraw(pid, _wantAmt)`, which transfers principal WEGG and pending EGG reward to the strategy, but the strategy only unwraps/transfers `_wantAmt` (principal) to VaultChef. The harvested EGG stays in the strategy as unaccounted `egg.balanceOf(strategy)` until the next `deposit()` folds it into `wantLockedTotal`.
- `entranceFeeFactor = 9990`, `entranceFeeFactorMax = 10000` = 0.1% per deposit; the two-round loop pays ~0.2% but captures a pro-rata slice of the pending rewards.

## Pinned-block state (BSC block 140618500, fork)
| Quantity | Value (wei / raw) | Human |
|---|---:|---:|
| `strategy.wantLockedTotal()` | `9243765864186080670773198` | 9,243,765.864186080670773198 EGG |
| `strategy.sharesTotal()` | `1184578243937320484853962` | 1,184,578.243937320484853962 shares |
| `idle EGG balanceOf(strategy)` | `0` | 0 EGG |
| `masterChef.pendingEgg(25, strategy)` | `50718319126553145235105` | 50,718.319126553145235105 EGG |
| `masterChef.userInfo(25, strategy).amount` | `9243765864186080670773198` | 9,243,765.864186080670773198 WEGG |
| `strategy.paused()` | false | live |
| `pool 60 want/alloc/strat` | EGG / 6000 / 0x0980.. | active |
| `masterChef.eggPerBlock()` | `700000000000000000` | 0.7 EGG/block |

`pendingEgg` accrues at `0.7 * 2500 / 18600 = 0.094086 EGG/block` (~18,000 EGG/day at 0.45 s/block) since `lastRewardBlock = 140078515`. At block 140618500 the 539,985-block gap yields the 50,718 EGG above.

## Exploit path (unprivileged, no admin role)
1. Borrow `A` EGG (flash swap from Pancake pair or own capital).
2. `VaultChef.deposit(60, A)` → shares minted against stale `wantLockedTotal`; `_farm()` harvests pending 50,718 EGG into the strategy as idle EGG (not in `wantLockedTotal` yet).
3. `VaultChef.withdraw(60, type(uint256).max)` → receives `x` EGG (principal; harvested EGG remains idle in strategy).
4. `VaultChef.deposit(60, x)` → shares minted against `wantLockedTotal` that still excludes the idle EGG; `_farm()` wraps `x + idle EGG` and adds it to `wantLockedTotal`.
5. `VaultChef.withdraw(60, type(uint256).max)` → redeems shares at the now-higher `wantLockedTotal`, capturing a pro-rata slice of the 50,718 idle EGG.
6. Repay flash swap (0.25% fee) and keep profit.

Before/after state for flash PoC (A = 1,640,000 EGG):
- Before: `wantLockedTotal = 9243765864186080670773198`, `sharesTotal = 1184578243937320484853962`, `pendingEgg = 50718319126553145235105`, `idle = 0`
- After: `wantLockedTotal = 9289639972225578746684258` (+45,874.108 EGG), `sharesTotal = 1184578243937320484853963` (+1 wei rounding dust), `idle = 0`, `pendingEgg` harvested to 0.
- Round 1 withdrawal `1638606910432164989958357` wei EGG; final withdrawal `1644844211087055069324045` wei EGG; flash repayment `1644110275689223057644111` wei EGG (principal + 0.25% = ceil(A*10000/9975)); **net profit = 733935397832011679934 wei = 733.935397832011679934 EGG**.

Own-capital variant (A = 9,243,765.864186080670773198 EGG) at same block: **net profit = 16,085,399,979,334,940,391,377 wei = 16,085.399979334940391377 EGG** (`W: 9243765864186080670773198 → 9278398783333298875616926`), confirmed by fork test.

## Economics (net positive after costs)
- EGG price at pinned block from EGG-BUSD pair reserves: `10,182.574723805185498927 BUSD / 10,731,289.533666663 EGG = $0.0009489/EGG` (WBNB pair implies `2.14e-6 WBNB/EGG`).
- Flash-swap path: gross profit 4,839.308 EGG, flash fee 4,105.372 EGG, net 733.935 EGG ≈ **$0.70**; BSC gas 1,451,282 gas × 0.05 gwei ≈ 0.0000726 BNB (~$0.04) → net ≈ +$0.66. Trustless, no initial capital.
- Own-capital path: 16,085.4 EGG ≈ **$15.26** for ~9.24M EGG (~$8.8k) locked for one tx, gas ~$0.05 → net ≈ +$15.2. Any amount in fuzz range [1e20, 1e24] wei is profitable (`testFuzz_ownCapital_extractable`, 1000 runs PASS).
- Ongoing: when idle EGG is folded, rewards resume accruing on the now-larger staked WEGG (9.289M EGG in MasterChef pool 25). Break-even for the two-deposit 0.2% cost is ~`0.002 * W` = 18,488 EGG pending; current 50,718 EGG is 2.7× break-even. After the exploit, the attacker can repeat as rewards accrue (~18k EGG/day).
- Gates: capital or flash liquidity (both available: EGG-BUSD pair reserves ~10.73M EGG, EGG-WBNB ~10.12M EGG); no permission, no oracle, no role, no timing constraint beyond harvesting pending rewards in the same tx.

## Reproduction
- Harness: `research/campaigns/remaining-defi-categories/waves/wave_7/work/goose-finance/fuzz/test/GooseExploit.t.sol`
- Run: `forge test --match-path test/GooseExploit.t.sol -vvv` (solc 0.8.20; BSC fork block 140618500)
- Result log: `.../work/goose-finance/fuzz/evidence/forge_test.log`
  - `test_pinned_state` PASS
  - `test_exploit_flashSwap` PASS (net +733.935 EGG after 0.25% fee)
  - `test_exploit_ownCapital` PASS (net +16,085.400 EGG)
  - `testFuzz_ownCapital_extractable(uint96)` PASS (1000 runs, all profit > 0)

## Related Goose families / scope notes
- Full discovery (`addresses/goose-finance.json`): Goose Finance is BSC-only; deployer `0x9e40..` has 496 code-bearing CREATE creations covering current VaultChef `0x3f64..` (288 pools), legacy VaultChef `0x3c78..`/`0xd6bf..`, GooseDollarChef `0xf4ce..`/`0x9b85..`, GooseDollarChefV2 `0x4006..` (the main DefiLlama TVL source, 9 active GUSD vault pools), HouseChefV3/V4, VaultRewardsChefEgg, WEGG, GUSD/Treasury, MasterChef/Timelock. Not to be confused with `addresses/goose.json` (Goose CeDeFi USDVault on ETH/BSC/Arb/opBNB; a different protocol).
- Sibling strategies with the same share-pricing ordering pattern (StrategyCakeStaking pid59 `0x46a2..`, GUSD Cake strategy `0xc5fa..`, 15725 LP strategies) currently have no harvestable want-token pending rewards (Pancake MasterChef v1 pool 0 `allocPoint=0`; 15725 reward is CAKE not want and is only claimable by the owner-only `earn()`), so StrategyGooseEgg (pool 60) is the live extraction path.
- Mitigation: in `_deposit` compute shares against true total assets including `egg.balanceOf(strategy)` and harvest/settle `_farm()` before minting; in `_withdraw` harvest and fold rewards before burning shares; or use `totalAssets = wantLockedTotal + IERC20(egg).balanceOf(address(this))`.

## Falsifier (what would overturn this positive)
At the same pinned block and state, running the exact four VaultChef calls with 1,640,000 EGG (or 9,243,765.864 EGG) fails to return more EGG than deposited + flash fee (i.e. `finalWithdraw <= repaid` / `profit <= 0`), or `pendingEgg(25, strategy) == 0`, `strategy.paused() == true`, or pool 60 no longer points to `0x0980..`; none of these hold at block 140618500.
