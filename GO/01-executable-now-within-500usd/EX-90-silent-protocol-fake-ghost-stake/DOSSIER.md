# Silent Protocol — free GHOST stake captures SHHH reward emissions (ignored `transferFrom` return value)

**Slug:** `silent-protocol`  
**Track:** privacy-ai (privacy/reward subsystem of the Silent stack)  
**Chain:** Ethereum mainnet (chain id 1)  
**Status:** EXTRACTABLE — live, zero-capital, unprivileged  
**Confidence:** HIGH  
**Pinned block:** 26,691,646 (Ethereum mainnet, 2026-12-23)  
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_15/work/silent-protocol/fuzz/test/SilentExploit.t.sol`

## Addresses

| Role | Address |
|---|---|
| Vulnerable `RewardDistributor` | `0xEc9d072e09641FB70Ac8B7B5Cda6217D0c517398` |
| `GHOST` token (6 decimals) | `0x15Acb6Cfff11FB49ac81c686A60fE2db3b6596AE` |
| `SHHH` reward token (18 decimals) | `0x3F9EBc26a5B327C2982Ec0A80C5BdAd589D59EF0` |
| SHHH/WETH Uniswap V2 pair | `0x54b866bA55deB44eF7549B245234d01Df632c837` |
| Uniswap V2 router | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |
| Existing live exploit contract (same bug) | `0x89b7554A6447846817cE1739A84cFCe352841330` |
| Existing exploit beneficiary | `0xb7Afc1585CE1Af2f228b42328733410c87E3433e` |

## Bug

`RewardDistributor.stakeGhost(uint256 amount)` calls:

```solidity
ghostToken.transferFrom(msg.sender, address(this), amount);
```

and then unconditionally converts `amount` into `gonsAmount`, records a new `GhostStake`, increments `ghostStakeCount[msg.sender]` and adds `gonsAmount` to `ghostRewardState.totalGonsStaked`.

The `Ghost` token's `transferFrom` is **non-reverting on insufficient allowance**:

```solidity
function transferFrom(address from, address to, uint256 amount) external ... returns (bool) {
    uint256 currentAllowance = allowedFragments[from][msg.sender];
    if (currentAllowance < amount) return false;          // <-- returns false, no revert
    ...
}
```

`RewardDistributor` ignores the boolean return value. With zero GHOST balance and zero allowance, `stakeGhost(amount)` succeeds, transfers **no GHOST**, and records a full stake of `amount`. The newly recorded stake immediately becomes entitled to SHHH emissions through `_earnedGhost` / `claimGhostRewards`, which calls `shhhhhhhToken.mint(msg.sender, reward)`.

The only inputs needed are `amount >= 1e6` fragments and `gonsAmount <= type(uint128).max` (max single stake ≈ `272e18` fragments = 272,000,000,000,000 GHOST at 6 decimals; repeated calls or multiple addresses bypass the per-stake cap because `totalGonsStaked` is `uint256`).

## Path

1. Attacker (any EOA, zero GHOST, zero allowance) calls `RewardDistributor.stakeGhost(272_000_000_000_000_000_000)`.
2. `Ghost.transferFrom` returns `false` because `allowedFragments[attacker][RewardDistributor] < amount`. No GHOST moves.
3. `stakeGhost` converts the amount to `3.4e38` gons, stores it in `ghostStakes[attacker][0]`, increments `ghostStakeCount`, and adds it to `ghostRewardState.totalGonsStaked`.
4. Repeat from the same or fresh addresses. Each max stake adds another `3.4e38` gons of phantom stake; the existing live stake at `0x89b7554A...` is exactly `3.4e38` gons.
5. Time passes. `getEffectiveTimeDelta` accrues `rewardRate * time * currentAmount / totalCurrentStaked` in `_earnedGhost`.
6. Attacker calls `claimGhostRewards(stakeId)` → `Shhhhhhh.mint(attacker, reward)` mints SHHH. The attacker can sell SHHH for WETH/ETH on the Uniswap V2 pair.

## Before / after state at the pinned block

| Variable | Before | After attacker calls `stakeGhost` twice |
|---|---:|---:|
| `GHOST.balanceOf(attacker)` | 0 | 0 (unchanged) |
| `GHOST.allowedFragments(attacker, RewardDistributor)` | 0 | 0 (unchanged) |
| `ghostStakeCount(attacker)` | 0 | 2 |
| `ghostStakes(attacker, 0).gonsAmount` | 0 | 340,000,000,000,000,000,000,000,000,000,000,000,000 |
| `ghostRewardState.totalGonsStaked` | 340,000,000,047,383,365,000,000,000,000,000,000,000 | 1,020,000,000,047,383,365,000,000,000,000,000,000,000 |
| `getTotalCurrentStaked()` | 272,000,000,037,906,692,000 fragments | 816,000,000,037,906,692,000 fragments |
| Attacker share of ghost emissions | 0% | 2/3 ≈ 66.67% |
| Pending SHHH after warping 1 day | 0 | ≈ 646.7 SHHH (18 decimals) |

Pinned-block reference values:

- `ghostRewardState.rewardRate = 11,227,792,859,814,951` SHHH wei/second → **970.08 SHHH/day** total Ghost reward emissions.
- Existing live exploit stake at `0x89b7554A...` holds `3.4e38` gons (`initialized = true`) with **0 GHOST balance and 0 allowance**. It was created by a constructor transaction at block 25,494,069 (`0xd69d19deb4675104a205b5c66570bdd5e2d25dedbbb9f0b3c3b1fb314c1ff44a`); its `beneficiary()` is `0xb7Afc1585CE1Af2f228b42328733410c87E3433e`. At the pinned block its pending reward is **161,936.210835971185327552 SHHH**.
- `Shhhhhhh.totalSupply = 833,299.839352602109317052` SHHH; custom inflation rate 5000 bps; `ghostRewardShare = 8500` bps (85%).
- SHHH/WETH V2 pair reserves: `198,176.517157692586745258` SHHH and `0.416807743804193933` WETH. A 1000 SHHH sale returns ≈ `0.0020864` WETH. At ETH ≈ `$1,525.89` (DefiLlama, 2026-12-23), the pair holds ≈ `$636` WETH and 1000 SHHH ≈ `$3.18`.
- Gateway holds 1.310948 ETH + 157.373740 USDT + 1,811.0251 USDC at the pinned block (unrelated value, not needed for this exploit).

## Economics

- Capital required: **0** (no GHOST, no flash loan, no bribe). Only gas for `stakeGhost` (~119k gas estimate from `eth_estimateGas` with zero balance/allowance) and later `claimGhostRewards` / swap.
- With two max stakes (2/3 of phantom stake), the attacker accrues **≈646.7 SHHH/day**, worth ≈ `$2.06/day` at the current marginal SHHH price, and can claim/sell continuously.
- Approximate pool extraction cap: the SHHH/WETH pair holds `0.4168` WETH (≈ `$636`). A fresh attacker can sell ~647 SHHH/day; fully draining the WETH reserve requires ~200 days of uninterrupted claims (or fewer if the existing live stake's 161,936 pending SHHH is also sold).
- The existing exploit contract already has 161,936.21 SHHH pending. A sale of that amount into the pair returns ~`0.1871` WETH (≈ `$285`).
- Net: strictly positive without capital. The only bound is finite DEX liquidity, not attacker funds. The exploit is live and already active on-chain.

## Why this is unprivileged

- `stakeGhost` is `external` with only `nonReentrant whenNotPaused ensureInitialized` modifiers. `paused()` is false and `isInitialized()` is true because `Ghost.allowedContractInteractions(0, RewardDistributor)` is true (set by the Ghost admin to enable staking). No owner/keeper/role check.
- No `transferFrom` success check, no balance-delta measurement, no allowance check in `RewardDistributor`.
- `claimGhostRewards` only checks `msg.sender`'s own stake mapping and calls `shhhhhhhToken.mint(msg.sender, reward)`, where `msg.sender == rewardDistributor` is authorized in `Shhhhhhh.mint`.

## Related dormant issue (DLMM KING vaults, not this target)

Not applicable to Silent. (No cross-target finding.)

## Risks / caveats

- Reward accrual requires time: the attacker cannot retroactively claim another user's already-accrued rewards (stakes are keyed by user). The existing live exploiter's 161,936 SHHH is theirs, not the new attacker's. The new attacker competes for future emission flow by adding more phantom stake (any number of addresses/repeats).
- `Shhhhhhh` inflation/emission could be paused or the keeper could stop calling `RewardDistributor.distributeRewards()`, which would reduce future flow; at the pinned block inflation is unpaused (`inflationPaused = false`) and `rewardRate = 1.122779e16` wei/s, with `lastRewardMintTime = 1788368411` (~Sep 2026), showing the keeper is active.
- Slippage/price impact limits total USD extraction from the V2 pool; the bug still produces unbacked SHHH claims and drains the pool.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_15/work/silent-protocol/fuzz
flock /tmp/phase6-heavy-1.lock -c 'forge test --match-path test/SilentExploit.t.sol -vv'
```

The harness forks Ethereum mainnet at block `26,691,646` with `forge-std`, proves the live exploiter stake has zero GHOST balance/allowance, demonstrates a fresh attacker staking twice with zero balance/allowance, proves 1-day accrual and `claimGhostRewards` minting, and swaps the claimed SHHH to ETH on the live V2 pair. A 1000-run fuzz test bounds arbitrary stake amounts to the protocol's `uint128` gons cap and asserts zero-token free stakes always record and accrue.

## Disclosure note

Reported as an internal campaign finding; no mainnet transaction was sent. The existing live exploit contract was not touched.
