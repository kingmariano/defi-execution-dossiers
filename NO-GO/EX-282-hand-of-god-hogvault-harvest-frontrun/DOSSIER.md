# Hand of God — HogVault harvest windfall capture via JIT deposit (`hand-of-god-hogvault-harvest-frontrun`)

- **Protocol:** Hand of God (Sonic; chain id 146)
- **Track:** `farm-leverage` (DefiLlama category `Farm`)
- **Status:** EXTRACTABLE (parent assigns campaign EX ID)
- **Primary contracts:**
  - `HogVault` (share vault, ERC-20 HOGLP shares): `0x95857D206f12384913B90dD88257A35901F3651D`
  - Strategy `HogAutoCompound`: `0xA5dFe9fB3E56845c31cd9C086a604aD86cb57e52`
  - Underlying LP `HOG-OS StableV1`: `0x784DD93F3c42DCbF88D45E6ad6D3CC20dA169a60`
  - `GHogRewardPool` (MasterChef where strategy stakes HOGLP): `0xa7141905e2972c295577882552bede5406daf5ec`
  - Reward token `GHOG`: `0x0e899dA2aD0817ed850ce68f7f489688E4D42D9D`
  - `OS`: `0xb1e25689D55734FD3ffFc939c4C3Eb52DFf8A794`
- **Pinned block:** Sonic **84,713,800** (`0x50ca148`, hash `0x1983397822db6d14f5a449e16f5414e44cbfa7c6b88ba1c0caa64b4e58ab39a0`, timestamp `1,798,429,555` = 2026-12-28).
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/hand-of-god/fuzz/test/HogVaultMainPoC.t.sol` → `test_exploit_hogvault_harvest_windfall` (local Sonic fork at block 84,713,800; PASS, gas 2,084,783).
- **PoC log:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/hand-of-god/evidence/poc_local.log`
- **Confidence:** HIGH (fork execution against deployed bytecode/state; source line-level trace; no privileged role or state modification used; profit is positive after gas although small in USD because Hand of God's remaining TVL is very small).

## 1. Bug

`HogVault.balance()` counts only HOGLP held by the vault plus `IStrategy(strategy).balanceOf()`:

```solidity
function balance() public view returns (uint) {
    return token.balanceOf(address(this)).add(IStrategy(strategy).balanceOf());
}
```

The strategy `HogAutoCompound` defines `balanceOf()` as only its unstaked + MasterChef-deposited HOGLP:

```solidity
function balanceOf() public view returns (uint256) {
    return balanceOfLpPair().add(balanceOfPool());
}
```

It does **not** include GHOG or OS sitting in the strategy, nor pending GHOG rewards in `GHogRewardPool`. At the pinned block the strategy holds `29.957095246151913708 GHOG` and `4.799564493232755029 OS` (plus pending MasterChef rewards claimed during `harvest()`), none of which is reflected in `vault.balance()` or the share price. The vault has `totalSupply = 3,339.375921397854251833 HOGLP shares` and `balance() = 7,311.564497691976380982 HOGLP` (price per share `2.189500274839190345` HOGLP).

`HogAutoCompound.harvest()` is permissionless when called by an EOA (`require(!Address.isContract(msg.sender), "!contract")`) and requires only that `block.timestamp >= lastHarvestTime + harvestInterval`. At the pinned block `lastHarvestTime = 1,790,197,609`, `harvestInterval = 10,800` (3h), and the timestamp is `1,798,429,555`, so harvest is callable. Harvest performs:

1. `IMasterChef(masterChef).deposit(poolId, 0)` — claims pending GHOG rewards into the strategy.
2. `chargeFees()` — swaps **all** strategy GHOG to OS with `amountOutMin = 0`, then transfers the 4.5% fee split (`callFee` 0.045% of OS to caller, `treasuryFee` 4.05% to treasury).
3. `addLiquidity()` — swaps half the remaining OS to HOG on the stable HOG-OS pair, adds HOG+OS liquidity with min amounts `0`, burns leftover HOG, and keeps the newly minted HOGLP in the strategy.
4. `deposit()` — deposits all strategy HOGLP into `GHogRewardPool`.

Because `balance()` excludes the GHOG/OS/pending rewards before harvest, any HOGLP deposited into the vault **before** harvest mints shares against the understated pre-harvest backing. The new LP minted by the harvest then immediately backs all shares, so the just-in-time depositor captures a pro-rata share of the one-time windfall and dilutes incumbent vault holders.

## 2. Path and before/after state

Unprivileged path (attacker needs only HOGLP capital for the duration; no admin role, no oracle manipulation, no contract deployment required):

1. Acquire HOGLP (here modeled by transferring existing holder LP; economically the attacker can buy/mint LP with capital).
2. Approve `HogVault` and call `HogVault.deposit(amount)`.
3. Call `HogAutoCompound.harvest()` as an EOA (the EOA restriction prevents calling from a contract, but does not prevent the attacker from depositing first and harvesting/withdrawing in subsequent transactions).
4. Call `HogVault.withdraw(shares)` to receive the proportional underlying HOGLP including the harvest increment.

PoC result at block 84,713,800 (from `poc_local.log`):

| State | Before | After deposit | After harvest | After attacker withdraw |
|---|---:|---:|---:|---:|
| Vault totalSupply | `3,339.375921397854251833` | `4,754.207072866385...` (attacker shares `1,414.831514685307170736`) | same | `3,339.375921397854...` |
| Vault `balance()` / strategy `balanceOf()` | `7,311.564497691976380982` | `10,409.338487946604402865` | `10,535.901709515384300561` (+`126.563221568779897696` HOGLP harvest gain) | — |
| Strategy GHOG | `29.957095246151913708` | same | `0` | `0` |
| Strategy OS | `4.799564493232755029` | same | `4.469864543312746347` | — |
| Price per share (HOGLP) | `2.189500274839190345` | — | `2.216121583074123246` | — |
| Attacker HOGLP | `3,097.773990254628021883` (deposit) | `0` (in vault) | — | `3,116.641701364197741342` |

- Harvest increment: `126.563221568779897696 HOGLP`.
- Attacker net HOGLP gain: **`18.867711109569719459 HOGLP`** (`attacker LP profit`), no loss.
- The strategy's GHOG is reduced from `29.957...` to `0`; the harvested value is converted into LP for the vault.
- On withdrawal the attacker also pays the MasterChef withdraw fee (0.5%, pool `withFee=50`) and strategy `securityFee` (0.1%, 10/10000) on withdrawn LP; those fees are already netted in the `18.867711...` profit figure.

## 3. Economics

At the pinned block (and DefiLlama prices timestamped 2026-12-28):

- HOG-OS pair reserves: `1,542.967106982265826749 OS` and `424,928.930628237157254908 HOG`; LP total supply `87,385.839825733391772970`.
- Value per HOGLP = `2 * 1,542.9671 OS / 87,385.8398 = 0.03531389319045928 OS`.
- Attacker net HOGLP profit `18.867711109569719459` × `0.03531389319045928 OS` = **`0.6662923348717871 OS`**.
- OS price from DefiLlama (`sonic:0xb1e25689D55734FD3ffFc939c4C3Eb52DFf8A794`) at timestamp 1798430889: `$0.02582309222981844`.
- Gross LP profit USD: `0.6662923349 × 0.02582309` = **`$0.0172057`**.
- Additional caller `callFee` paid in OS by harvest: approximately 0.045% of the swapped OS balance (~`0.055 OS` = **~`$0.00143`**), bringing gross to ~**`$0.0186`**.
- Gas: pinned gas price 55 gwei; local PoC execution gas 2,084,783 for deposit+harvest+withdraw (plus practical approve tx). At 55 gwei, ~`0.13-0.15 S` = **~$0.0032-0.0038** at S `$0.024996` (CoinGecko `sonic-3`). Net profit after gas is about **`+$0.015`** (positive).
- The small USD size reflects the protocol's low remaining TVL (~`$6.7` in this vault at pin: `7,311.56 HOGLP × 0.035314 OS × $0.02582`). The bug is still an unprivileged value transfer from existing vault holders to the JIT depositor: without the attacker, the full `126.56 HOGLP` harvest increment would accrue to incumbent shares; with the attacker, ~30% of the harvest LP was captured by the attacker net of fees.

Capital requirement: attacker deposited `3,097.77 HOGLP` (~`$2.82`), returned on withdrawal minus the fees already accounted. Attacker profit is positive for any deposit size where pro-rata harvest share exceeds withdraw fees; optimum is around `sqrt(harvestGain × existingAssets / feeRate) - existingAssets` ≈ `5,100 HOGLP` deposit, netting roughly `21 HOGLP` (~`$0.019`).

## 4. PoC / reproduction

Local Foundry fork:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_38/work/hand-of-god/fuzz
forge test --match-test test_exploit_hogvault_harvest_windfall -vv
```

The test:
- forks Sonic at `84713800` via `vm.createSelectFork("https://sonic-rpc.publicnode.com", 84713800)`;
- transfers `9.7976655e18` HOGLP from an existing EOA holder `0x2A3be5B2447B36bb8C268F5DACE810a535EB1E77` to attacker `0x00000000000000000000000000000000000A11cE` (modeled attacker capital; the holder signature is not needed in the fork, equivalent to the attacker funding the same LP);
- attacker approves and deposits into `HogVault`;
- prank as attacker EOA calls `HogAutoCompound.harvest()` — succeeds because `Address.isContract(attacker) == false`;
- attacker withdraws shares and receives `18.867711109569719459` more HOGLP than deposited.

No protocol state is modified outside the normal public entrypoints; no admin/governance role, `vm.store`, or oracle manipulation is used. The only modeled element is the attacker's starting HOGLP balance (obtained from an existing holder in the test rather than bought/minted on-chain).

## 5. Root cause and fix

- **Root cause:** strategy NAV (`balanceOf()`) omits unharvested reward tokens and idle non-LP tokens, while `harvest()` converts them into LP that is credited to current shareholders. Because harvest is permissionless and share minting uses the stale NAV, a just-in-time depositor can capture a pro-rata share of accumulated rewards/losses.
- **Fix options:**
  1. Make harvest atomic with vault accounting or add a harvest cooldown/withdrawal fee that covers windfalls; or
  2. Include pending rewards and idle strategy tokens at fair value in vault share pricing (or checkpoint/distribute windfall to pre-harvest holders); or
  3. Have harvest send the converted LP reward to a separate distributor for existing shareholders / use a time-weighted deposit lock so deposits cannot capture already-accumulated strategy rewards.
  - Also enforce non-zero slippage guards on `chargeFees`/`addLiquidity` (current `HogAutoCompound` uses `amountOutMin = 0`, allowing sandwiching of the harvest swap).

## 6. Risks and caveats

- **EOA-only harvest:** `HogAutoCompound.harvest()` reverts when `msg.sender` is a contract. The exploit is therefore a multi-transaction EOA sequence (or contract creation), not a single flash-loan transaction; the attacker must hold HOGLP across the deposit→harvest→withdraw transactions and bear 0.6% withdrawal fees (included above).
- **State dependence:** the windfall is one-time; after `harvest()` runs, `strategy GHOG -> 0` and the same JIT capture is no longer available unless rewards accumulate again (the reward pool continues emitting post-`poolEndTime`, see below).
- **Value is dust:** at the pinned block the vault's entire TVL is ~$6.7 and the harvest windfall is ~$0.12; net attacker profit is ~$0.015 after gas. It is an economically positive extraction at block 84,713,800, but not a material loss; a higher-value state or larger unharvested balance would scale the same bug.
- **Related observations (not selected as primary EX):**
  - `GHogVault` (`0xbb501dc6...`, strategy `0x05974c4c...`) has a much larger unaccounted `1,295.386638402252091572 GHOG` (~$8.7) but its newer `GHogAutoCompound.harvest()` currently **reverts** at block 84,713,800 with `BaseV1Router: INSUFFICIENT_A_AMOUNT`, because `addLiquidity` enforces 2% min amounts on both sides while the post-swap ratio is ~3.8% off. Therefore the windfall is currently stuck, not extractable, unless pool reserves are manipulated to make the 2% check pass (not demonstrated/profitable).
  - `GHogRewardPool.getGeneratedReward` ignores `poolEndTime` in `updatePool`/`pendingShare` (only `getTotalEmittedShares` clamps), so emissions continue after the March 2026 end date at `sharePerSecond=236e12`; staking can earn continued emissions but rate is tiny and requires capital lockup.
  - Legacy `ZapHogOs 0xee671a7a...` holds `48.458046761861551571 HOG` (~$0.005) but its verified source has **no sweep** in `zapInToken`; only `onlyOwner withdraw(address)` can recover it. Later Zap versions contain a residual sweep, but their HOG/OS/GHOG balances are zero at pin.
  - `TreasuryV2` stale epoch 28 (`nextEpochPoint` long past) with permissionless `allocateSeigniorage` only mints when oracle price condition is met; HOG trades far below peg (HOG/OS ~0.00363 OS), so no profitable mint was demonstrated.
  - Aiden's Garden (old `0x39d338...`, new `0x285225...`) holds LP/strategies with unharvested GHOG (~718.59 GHOG old, ~113.21 GHOG new), but its unverified mains/strategies and stale drip/VRF state did not yield a demonstrated unprivileged extraction path; core finding is on the verified HogVault/strategy.
