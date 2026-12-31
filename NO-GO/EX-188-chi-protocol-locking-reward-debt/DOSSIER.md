# Chi Protocol — StakingManager locked-balance reward-debt reset (EXTRACTABLE)

- **Protocol:** Chi Protocol (DefiLlama slug `chi-protocol`; queue rank 1298, wave 26 agent 24)
- **Track / category:** `stablecoins` — Partially Algorithmic Stablecoin
- **Chain:** Ethereum mainnet (chain id 1). Documented Base L2 tokens USCL2/CHIL2 audited separately (canonical bridge, no mint path).
- **Pinned block:** `26697005` (timestamp `1798076327`, base fee `0.063146577 gwei`, WETH oracle `$1528.07`).
- **Severity / confidence:** EXTRACTABLE — HIGH (deployed-code fork PoC; positive net after gas at pinned state; timing/gas gate below).

## Core addresses

- `StakingManager` proxy: `0x1402452D1FF1066AcB48Aa2d5E4c0Ca81a8a6B16`
  - implementation: `0x3881d1aAfbc7C519aE7D65177365db9bc283b75D` (verified source, `REWARD_PER_STAKED_TOKEN_BASE = 1e18`)
- `LockingManager` (LP_USC_ETH) proxy: `0x06Ad9F7DCF8DB10B1a39168e32ace2425a1F88aE`
  - implementation: `0xb8aff422aE47A9074271cfc14689EFfF2d4Ac10c` (verified `LockingManager`)
- `LP_USC_ETH` UniswapV2 pair: `0x88d1fFB9F94Fc881ea0D83Dddcdb196EE9DA8739` (token0 USC, token1 WETH)
- `stLP` (staked LP token, StakedTokenBeaconProxy): `0x044bCdf7deA1a825B7be24573b738462a4FE9D3f`
- `CHI` reward token: `0x3b21418081528845a6DF4e970bD2185545b712ba`
- `USC` token: `0x38547D918b9645F2D94336B6b61AEB08053E142c`
- `WETH`: `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`
- Owner/governance: Safe `0xcdB8d92FA641106fdAEe3CCC6B53a029eDb9c458` (3-of-8, no modules, guard 0, standard fallback handler); ProxyAdmin `0x347451E2BC19CB63E6A370d5Ab8d09591B8704Ea` owned by the Safe.

## Bug

`StakingManager.updateHook` maintains `rewardDebt[user][rewardToken]` on every transfer of the `StakedToken` (stLP). For a transfer of `value` from `sender` to `recipient` it computes:

```
senderCurrentBalance    = getUserStakedBalance(sender, stakingToken)     = stakedToken.balanceOf(sender) + lockingManager.getUserBalance(sender)
recipientCurrentBalance = getUserStakedBalance(recipient, stakingToken)  = stakedToken.balanceOf(recipient) + lockingManager.getUserBalance(recipient)
_updateUserRewards(sender,    senderCurrentBalance,    senderCurrentBalance - value)
_updateUserRewards(recipient, recipientCurrentBalance, recipientCurrentBalance + value)
```

When a user **locks** stLP into the configured `LockingManager` (`lockingManager == 0x06Ad...` for `LP_USC_ETH`), `LockingManager.lock` first calls `safeTransferFrom(lockToken=stLP, user, lockingManager, amount)` and only **after** the transfer pushes the lock entry that makes `lockingManager.getUserBalance(user)` return `amount`.

During that transfer hook:
- `senderCurrentBalance = stLP.balanceOf(user) + getUserBalance(user)` = `V + 0 = V` (pre-lock).
- `senderFuture = V - V = 0`, so `_updateUserRewards` sets **`rewardDebt[user][CHI] = 0`** (instead of `V * rewardPerStakedToken`).
- After the transfer completes, the lock entry is recorded, so `getUserStakedBalance(user) = stLP.balanceOf(user) (0) + getLockedBalance(user) (V) = V`.

Thus the user has effective staked balance `V` and zero reward debt. `StakingManager.claimRewards(LP_USC_ETH, user)` computes:

```
userTotalRewards = (accrued + userStakedBalance * rewardPerStakedToken - rewardDebt) / 1e18
                 = (0 + V * 268819476789783162499927 - 0) / 1e18
                 = V * 268,819.47678978316 CHI per 1 stLP
```

which pays out historical LP staking rewards that the freshly locked position never earned. Normally a new staker gets `rewardDebt = V * rewardPerStakedToken` at mint (`updateHook` sender=0 recipient=user), so `claimRewards` returns 0 (verified by control test).

The principal is recoverable because `LockingManager.withdrawAllUnlockedPositions()` zeroes `userLocks[msg.sender][i].amount` **before** transferring stLP back to the user (unlike `withdraw(uint256)`, which updates the lock after the transfer). That ordering makes the StakingManager hook see effective balance 0 → future `V` and set `rewardDebt = V * rewardPerStakedToken`; then `StakingManager.unstake` burns stLP with a clean `senderCurrentBalance = V` and returns the underlying LP. The attacker can then remove liquidity and sell the stolen CHI.

## State at pinned block (before / after)

Before (block `26697005`):
- `StakingManager` CHI balance = `658,488.986109544001879107 CHI` (`658488986109544001879107` wei).
- `StakingManager.getRewardTokenData(LP_USC_ETH, CHI).rewardPerStakedToken = 268819476789783162499927`; lastUpdated `1759489619`; config ended `1743346620` → `_getTotalPendingRewards()` = 0 (frozen accumulated reward rate).
- `LP_USC_ETH` reserves: `2316.582188263441756286 USC` / `0.040380358416862917 WETH`; total LP supply `8.742549313531445818` (1000 wei locked at zero); `StakingManager` holds `8.742549313531444818` LP (all user LP staked).
- `LockingManager 0x06Ad` holds `0.593770178709604864 stLP` from two historical locks + `20,000 CHI` rewards; `totalLockedAmount = 0.593770178709604864`.
- Attacker: 0 stLP, 0 CHI, 0 LP.

Executed PoC (fork block `26697005`, `ChiExploit.t.sol`):
1. Attacker swaps `0.011291399802578304 ETH → 505.035862548259531027 USC`, then adds liquidity with `505.035862548259531027 USC + 0.014405422931394323 WETH`, minting `2.437460318152813217 stLP-equivalent LP` (capital `0.0256968 ETH`; router refunds excess).
2. `StakingManager.stake(LP_USC, 2.437460318152813217, attacker)` → stLP minted 1:1.
3. `LockingManager.lock(stLP, 2.437460318152813217, 1)` → `getUserStakedBalance(attacker) = V` while `rewardDebt[attacker][CHI] = 0`.
4. `StakingManager.claimRewards(LP_USC, attacker)` → **attacker receives `655,236.807421697655458621 CHI`** (= `V * R / 1e18` exactly).
5. `vm.warp(1798150802)` (earliest timestamp yielding LockingManager epoch `747`, i.e. ~20.7 hours after pin; lock `endEpoch = 747`), `LockingManager.withdrawAllUnlockedPositions()` returns all `2.437460318152813217 stLP`.
6. `StakingManager.unstake(LP_USC, V, attacker)` returns all LP; remove liquidity returns `505.035862548259519586 USC + 0.014405422931394322 WETH`; selling USC and the `655,236.807... CHI` into the UniswapV2 pairs ends with attacker ETH `0.052284485586776225 ETH` from `0.05 ETH` initial capital.

After:
- `StakingManager` CHI: `658,488.986109544001879107 → 3,252.178687846346420486 CHI` (−655,236.807421697655458621).
- Attacker net WETH/ETH before gas: **+0.002284485586776225 ETH** (0.00005 held as WETH dust from liquidity removal + CHI sale proceeds; measured as ETH balance delta after all trades).
- `rewardDebt[attacker][CHI]` reset to 0 by the unstake burn; attacker's stLP/LP/CHI positions closed (no residual claim).

## Economics (net after gas, exact gate)

- Gross extracted CHI: `655,236.807421697655458621 CHI`; sold into CHI/WETH pair (reserves `25,437,950.024317871761155827 CHI` / `0.093355003807269029 WETH`) yields `0.002348728954622431 WETH`; full liquidity round-trip (buy 505 USC, add, remove, sell USC) costs `-0.000064243367846206 ETH` (0.3% V2 fees + rounding).
- Net before gas: `+0.002284485586776225 ETH` = **+$3.49** at WETH oracle `$1528.07`.
- PoC gas (`forge test --match-test test_exploit`, all calls): `7,959,134 gas`. At pinned base fee `0.063146577 gwei`: gas cost `0.000502592067984318 ETH` (`$0.77`). **Net after base-fee gas = `+0.001781893518791907 ETH` ≈ `+$2.72`.** Priority fee/shared calldata adds a few thousandths; still positive.
- Gate/trigger (exact): needs `0.0257 ETH` working capital locked until LockingManager epoch 747 (at pin: `1798150802 - 1798076327 = 74,475 s` ≈ `20h 41m`; any time this is past epoch start). Profitable while base fee `< ≈0.287 gwei` (net=0 at `0.287 gwei` at pin gas; current `0.063 gwei`); gas rises or CHI/WETH liquidity falls below ~`0.00235 WETH` proceeds, profit shrinks / turns negative. Capital is recoverable after the lock epoch; no flash loan is possible because principal must stay locked until epoch 747.
- Maximum theoretical over-credit if a larger fresh LP position could be minted: `Vmax = 658,488.986 * 1e18 / 268,819.47678978316 = 2.44955832059922654 stLP`, capped by the StakingManager CHI balance. PoC deliberately stakes 99.5% of Vmax (minting more LP than Vmax would make claim transfer exceed the balance and revert).

## Why other Chi surfaces are not the same finding / do not add extraction

- **ArbitrageV5** `0x594f...` is sole practical minter of USC/CHI (plus Safe 3/8). `getArbitrageData()` reverts at pin (`PriceSlippageTooBig`: USC TWAP oracle $0.3245 vs spot $0.0266; priceTolerance 35%), and `onlyWhenMintableOrBurnable` also fails reserve check (`reserveValue $0.72` vs supply value $7,033.96; tolerance 100% requires supply ≤ 2×reserve). `mint`/`burn` revert; `executeArbitrage*` only for EOAs B299/E36f/28fD/72f5 and Safe (non-permissionless).
- **Legacy Arbitrage V1–V4** hold WETH/USC/CHI but are no longer USC/CHI minters (`isMinter` final set = Safe + ArbitrageV5 only; all old arbitrages false in UpdateMinter history); public `mint*/burn` paths call `USC.mint`/`USC.burn` and revert; `executeArbitrage`/`claimRewards` are owner/arbitrager-gated to EOAs/Safe.
- **ReserveHolder V1/V2, adapters**: RV2 holds `0.000285 stETH` + `0.000171 weETH` (`$0.717`); `redeem`/`swapReserveForEth` only A5, `rebalance` only EOAs B299/E36f, `claimRewards` only claimer `0xE36f...`; RV1 holds 1 wei stETH (though its legacy view reports `$22,630` — stale/inflated view, not spendable balance). Public `deposit` only pulls caller funds; adapter deposit requires real stETH/weETH.
- **stUSC / wstUSC**: `stUSC` holds zero USC (`USC.balanceOf(stUSC)=0`) while `totalStaked=8,725.9`, `totalSupply=11,551.7` includes unfunded virtual emissions; `wstUSC` holds 7.3589 stUSC backed by 0 USC; `wstUSC2` empty. Deposit/withdraw cannot create USC because contract has no USC balance and transfers revert; no value to extract.
- **ChiStaking / USCStaking / LPStaking / ChiLocking / ChiVesting**: `StakingWithEpochs` tracks `stakes[msg.sender].shares` separately from ERC20 (transfers do not move shares) and fresh stakes get `addSharesNextEpoch` for epoch+1, so no past-reward capture; migrations (`migrateToV2`/`migrateLpStaking`) only approve the caller's own unstaked amount to a caller-supplied target; `initializeUscRescue`/`initializeUscRewardBoots` are already consumed (`slot0=4` on USCStaking). `ChiLocking` withdraw functions are only callable by chiLockers (ChiStaking/USCStaking/LP_USC/LP_CHI) and scoped to `msg.sender`; `ChiVesting.withdrawChi` only pays `vestingData[msg.sender]` and `chiVesters` = TimeWeightedOffering whose `vest` is onlyOwner (Safe 0x04ad, 2/6). `USCStaking` (impl 0xc548), `LPStaking` (impl 0xb9cd) have no other permissionless value transfer.
- **LockingManager 0x06Ad / 0x371a / 0x96f3** principal withdrawals are user-scoped; `LockingManager 0x06Ad` reward token balance is 20,000 CHI and `rewardsPerEpoch=10,000e18` with expired historical positions. A secondary small claim (`≈10,000 CHI`) is possible on the same PoC lock if held to epoch 748, but adds only ~$0.05; not needed for the primary finding.
- **Base L2 tokens** `USCL2` (`0x3854...`) supply `2 USCL2`, `CHIL2` (`0x3b21...`) supply `0`; `mint`/`burn` only canonical `L2StandardBridge 0x4200...0010`; `setBridge` onlyOwner deployer EOA `0xb299...`; no unprivileged mint path.

## PoC and reproduction

- Harness: `waves/wave_26/work/chi-protocol/fuzz/test/ChiExploit.t.sol`
  - `test_exploit_staking_manager_locking_reward_debt()` — full deployed-code fork exploit + unwind + net balance assertion (PASS, gas `7,959,134`).
  - `test_control_no_lock_claim_is_zero()` — control: same fresh stake without lock has 0 claimable CHI (PASS).
  - `testFuzz_overcredit_equals_locked_balance_times_reward_per_token(uint96)` — 24 fuzz runs over 1%..98% of `Vmax`; claim equals `V*R/base` and `<=` StakingManager balance (PASS, ~6.87M gas/run).
- Run:
  ```bash
  cd waves/wave_26/work/chi-protocol/fuzz
  forge test --fork-url https://mainnet.gateway.tenderly.co --fork-block-number 26697005 -vv
  forge test --match-test testFuzz --fuzz-runs 24 -vv
  ```
- Logs: `waves/wave_26/work/chi-protocol/fuzz/test.log`, `fuzz.log`.
- Evidence: `waves/wave_26/work/chi-protocol/evidence/{inventory_pin.json, code_hashes_pin.json, proxy_slots_pin.json, deployer_creations_sources.json, key_contract_logs.json, role_events.json}`; address map `addresses/chi-protocol.json`.

## Falsifier (what would overturn this finding)

A pinned-block observation that `StakingManager.getUserStakedBalance(attacker, LP_USC_ETH)` did **not** include `lockingManager.getUserBalance(attacker)` after `LockingManager.lock`, or that `rewardDebt[attacker][CHI]` after lock equaled `V * rewardPerStakedToken`, or that `claimRewards` did not transfer `V * rewardPerStakedToken / 1e18` CHI (or reverted), or that `withdrawAllUnlockedPositions`/`unstake` could not return the locked stLP/LP after epoch 747. All are directly contradicted by the passing fork tests at block `26697005`; a StakingManager patched to set future reward debt from the post-lock effective balance would fix it (and would turn over-credit to 0).
