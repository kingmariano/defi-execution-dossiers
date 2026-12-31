# Arable Protocol — permissionless reward-release JIT sniping (Farming v2 + DStaking2)

- **Protocol:** Arable Protocol (Arable / ACRE, Avalanche C-Chain)
- **Target:** `arable-protocol` (queue rank 1644; wave 33 agent 23 target B)
- **Category / track:** Synthetics / `basis-options`
- **Verdict:** **EXTRACTABLE** — confidence **MEDIUM** (deterministic fork PoC at pinned block; positive net USD is small because ACRE liquidity is shallow)
- **Chains / pinned state:** Avalanche C-Chain (`chain_id 43114`), block **104254520**
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_33/work/arable-protocol/fuzz/test/ArableRewardSniping.t.sol`
  - CI job: `wave 33 / arable-protocol / poc2`, run id `52201030527` (artifact `waves/wave_33/work/arable-protocol/ci-artifacts/run-52201030527/`)
  - Reproduction: `AVALANCHE_RPC=https://api.avax.network/ext/bc/C/rpc forge test -vv`
- **Result JSON:** `research/campaigns/remaining-defi-categories/waves/wave_33/results/arable-protocol.json`

## Affected addresses (verified on Avalanche, block 104254520)

| Role | Address |
|---|---|
| ACRE token (18 dec) | `0x00EE200Df31b869a321B10400Da10b561F3ee60d` |
| ArableVesting | `0xad1cDD8Fd63d21B39967222c9169735A7f5656CB` |
| RootDistributor | `0x842C14962E09FeA54eC9E320a8beE90aD8B32316` |
| Farming v2 (factory child) | `0x598EBAC38cF211749b1277c9a34d217226A476Af` |
| FarmingFactory | `0x45f20B41eEf20EDcf67A3884519CEdc2dd59Da1f` |
| TokenLocker | `0x078310e7d6ada2A2dd7EEBee4fB04F4D199a65Fe` |
| Pangolin ACRE/WAVAX pair (pool 0) | `0x64694FC8dFCA286bF1A15b0903FAC98217dC3AD7` |
| StakingRoot proxy | `0xfBBd365BCb6eC0485036F3223717927d99EEDFAf` |
| DStaking2 (validator dStaking) | `0x2B49D8320a98f0e44415455e462701c6ed79CBeC` |
| WAVAX | `0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7` |
| USDT.e (pool 2) | `0xc7198437980c041c805A1EDcbA50c1Ce5db95118` |

Farming v2 pools at pin: pool0 = WAVAX-ACRE LP (alloc 165, 11,465.21 LP staked), pool1 = AFT (alloc 748, 5,000 AFT), pool2 = USDT.e-ACRE LP (alloc 180), pool3/4 alloc 0; totalAllocPoint 1093. Farming v2, ArableVesting, RootDistributor, TokenLocker, StakingRoot, DStaking2 are all live and unpaused (`paused() == false`).

## Bug

The v2 reward pipeline splits newly arrived ACRE rewards across **current instantaneous stakers only**, and every step of the pipeline is permissionless:

1. `ArableVesting.release()` is callable by anyone and transfers all accrued-but-unreleased ACRE to `RootDistributor.beneficiary`.
2. `RootDistributor.releaseToMember(Farming)` is callable by anyone and transfers Farming's allocation to the `Farming` contract.
3. `Farming.claim(pid)` calls `massUpdatePools()`, which credits the entire new distributable ACRE balance to the pools pro-rata by `lpSupply = lpToken.balanceOf(Farming)` at that instant. Rewards are not time-weighted and there is no lock/cooldown on `deposit()`. Only withdrawal is delayed (`requestWithdraw` locks LP for 14 days in `TokenLocker`), and the reward can be claimed immediately before requesting withdrawal.

An attacker can therefore acquire LP just before triggering `release()`, capture a large share of the accrued vesting release, claim and sell the reward immediately, then initiate the 14-day LP withdrawal. Existing stakers lose the rewards that accrued during the prior release interval.

The same pattern exists in `StakingRoot`/`DStaking2`: `DStaking2.claimRewardsFromRoot()` is public and pulls `dStakingRewardInfos[2].rewardsAmount` (362,931.76 ACRE) from `StakingRoot` into `DStaking2`; the next `DStaking2.claim()` calls `_updatePool()` and distributes that entire balance to current delegators pro-rata by instantaneous `delegatedAmount`. DStaking2's `lockupDuration` was set to **5 seconds** (not 14 days).

## Path and exact before/after state (Avalanche block 104254520)

### Vector 1 — Farming v2 / `ArableVesting.release()` (primary, ~$8.67)

Before attack (pinned):
- `ArableVesting` holds `326,798,334.178927786233722307` ACRE.
- `ArableVesting.totalReleased = 573,201,665.821072213766277693` ACRE; `block.timestamp = 1798418139` → `release()` is due to transfer **201,128,803.765713963583065559 ACRE**.
- `RootDistributor` allocation: FeeCollector 2, TeamDistributor 25, Farming 42, Community 3, AcreBridge 25 (sum 97). Farming share = floor(201,128,803.765713963583065559 × 42 / 97) plus 1,000 wei dust = **87,086,698.537731... ACRE**.
- Farming pool0 (WAVAX-ACRE) alloc = 165/1093 → already-vested reward for pool0 = **13,146,665.378523... ACRE**.
- Pool0 state: token0 = ACRE reserve `45,068,657.478011212805716532`, token1 = WAVAX reserve `8.414046736777049078`, LP total supply `16,956.450639533709168097`, staked in Farming `11,465.206809742297425459`.

Attacker steps (test `testFarmingVestingReleaseJitSniping`):
1. Wrap 88 WAVAX (`vm.deal` + WAVAX.deposit).
2. Swap 20.24 WAVAX → **31,806,479.422456766866097112 ACRE** in pair0.
3. Add liquidity with 67.76 WAVAX + proportional ACRE, minting **40,115.635128767088283275 LP**.
4. `Farming.deposit(0, lpMinted, false)`.
5. Call `ArableVesting.release()` (RootDistributor ACRE becomes **201,128,803.765713963583066565** including dust) and `RootDistributor.releaseToMember(Farming)` → Farming ACRE becomes **97,274,398.822412418678016631** (includes 10,187,700.28 ACRE already distributable/previously accounted, new distributable 87,086,698.54 ACRE).
6. `Farming.claim(0)`: `massUpdatePools()` raises pool0 `accTokenPerShare` using `lpSupply = 11,465.2068 + 40,115.6351 = 51,580.8419 LP`; attacker share = 40,115.6351 / 51,580.8419 = **77.77%** of pool0 release. Attacker receives **10,224,471.173105990798759046 ACRE** (recorded reward).
7. Sell captured ACRE + leftover buy ACRE to pair0 for **18.558453467309073364 WAVAX**.
8. `Farming.requestWithdraw(0, lpMinted, false)` locks LP in TokenLocker for 14 days (`unlockTime = now + 1,209,600`). Warp 14 days + 1 s, `TokenLocker.releaseLock(lockId)` returns LP.
9. `pair.burn` returns ACRE + WAVAX; sell all returned ACRE to pair0 for **16.248336311114783563 WAVAX**.

Final WAVAX = **89.521228794954451150 WAVAX** vs initial 88 WAVAX → **profit 1.521228794954451150 WAVAX** (≈ **$8.67** at the pinned AVAX reference price $5.70; ~1.73% over 14 days on 88 WAVAX). Net of a 5% APY 14-day opportunity cost on 88 WAVAX (≈0.169 WAVAX), net is ≈1.35 WAVAX (~$7.70). Gas on Avalanche C-Chain is negligible (<$0.02).

### Vector 2 — `DStaking2` / `StakingRoot` reward pull (secondary, ~$0.29)

Before attack (pinned):
- `StakingRoot` holds `362,931.759134568564464306` ACRE; `dStakingRewardInfos[2].rewardsAmount = 362,931.759134568564464305` ACRE, allocated to DStaking2 `0x2B49...`.
- DStaking2 `poolInfo`: accTokenPerShare `222595111895`, delegatedAmount `383,015.728164028924379676` ACRE, rewardsAmount `29,330.126562104164` ACRE, lockupDuration **5** seconds. `getTotalDistributableRewards() == 0` before the pull.
- DStaking2 commissionRate = 100 / 1000 = 10%.

Attacker steps (test `testDStakingRootRewardJitSniping`):
1. Wrap 1 WAVAX, swap → **4,774,543.444777886456950624 ACRE**.
2. Approve/delegate all ACRE to DStaking2 `0x2B49...`.
3. Call `DStaking2.claimRewardsFromRoot()` (public): StakingRoot transfers 362,931.759134568564464305 ACRE to DStaking2.
4. Call `DStaking2.claim()`: `_updatePool()` distributes the 362,931.76 ACRE across delegatedAmount (383,015.73 + 4,774,543.44 = 5,157,559.17 ACRE); commission 10% applied; attacker receives **302,381.427728507306389038 ACRE**.
5. `DStaking2.undelegate(4,774,543.44 ACRE)` creates TokenLocker lock with 5-second unlock. Warp 6 s, `TokenLocker.releaseLock(lockId)`.
6. Sell all ACRE to pair0 → **1.050604691399981443 WAVAX** final vs 1 WAVAX initial → **profit 0.050604691399981443 WAVAX** (~$0.29; 5.06% in 6 seconds).

## Economics summary

| Vector | Capital at risk | Lock | Gross reward captured | Gross profit | Net after opportunity cost | Notes |
|---|---:|---:|---:|---:|---:|---|
| Farming v2 JIT + vesting release | 88 WAVAX | 14 days on LP | 10,224,471.17 ACRE | 1.5212 WAVAX (~$8.67) | ~1.35 WAVAX (~$7.70) | Permissionless triggers; reward pool 13.15M ACRE in pool0 (larger with pool2: 14.34M ACRE); both-pool optimization ≈$17 gross vs single-pool $8.67 |
| DStaking2 root-reward JIT | 1 WAVAX | 5 seconds | 302,381.43 ACRE | 0.0506 WAVAX (~$0.29) | ~0.0506 WAVAX | 10% commission; tiny absolute value; lock is only 5 s |

Only ~$100–$300 of external ACRE liquidity exists (Pangolin pools + small Osmosis pools), and selling 10.2M ACRE into the ~$48 pool moves price significantly; the PoC marks the full round-trip to WAVAX so the reported profit is already **after** slippage and 0.3% swap fees. The profit is small in USD but strictly positive and permissionless, and can be repeated on every future release interval (vesting releases are bot-triggered periodically and the first caller of `release()` can always capture the JIT window).

## Root cause / fix direction

- Reward distribution must be time-weighted (e.g., accrue per block/second against prior stake, or require a minimum staking duration / use checkpointed balances) rather than crediting all new balance to instantaneous `balanceOf(this)`.
- Do not make reward release atomically capturable by new stake: accrue to pre-existing stake snapshot or add a deposit-delay for reward eligibility.
- If keeping JIT-resistant simple design, `massUpdatePools()` should be called before new deposits (already is) **and** reward accounting should not distribute the full vested amount to current stakers without checkpointing; alternatively stream vested ACRE over time (per-second `rewardRate`).

## Risks / caveats

- **State-dependent**: once a third party calls `ArableVesting.release()`, the 201.1M ACRE moves to RootDistributor; however RootDistributor.releaseToMember(Farming) can still be called later and rewards already sitting in RootDistributor as Farming pending would be distributed only when released to Farming, so the window remains until Farming's pending is actually released or claimed. For DStaking2, once anyone calls `claimRewardsFromRoot()`, the reward is in DStaking2 and can still be captured by staking before the next `claim()` triggers `_updatePool()`, unless `claim()` is called first.
- 14-day LP lock (Farming) exposes capital to AVAX/ACRE price movement and impermanent loss. Profit is small relative to capital; the attack is still net-positive at the pinned state even after 5% APY opportunity cost on 88 WAVAX.
- ACRE token has an owner blacklist function; the deployer EOA could blacklist the attacker. The owner also controls ProxyAdmin (owner `0x16a5...`), can pause/upgrade Farming/StakingRoot or withdraw via owner functions. This does not remove the unprivileged path at the pinned block.
- No mainnet transaction was broadcast; PoC is a read-only fork simulation (`vm.createSelectFork`) with `vm.warp` for lock expiry.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_33/work/arable-protocol/fuzz
AVALANCHE_RPC=https://api.avax.network/ext/bc/C/rpc forge test -vv
```

Expected: `testFarmingVestingReleaseJitSniping()` and `testDStakingRootRewardJitSniping()` PASS; logs show `profit WAVAX (wei): 1521228794954451150` and `DStaking profit WAVAX (wei): 50604691399981443` at fork block 104254520.
