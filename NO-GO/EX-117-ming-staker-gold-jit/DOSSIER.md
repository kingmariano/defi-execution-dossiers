# MING — permissionless `pushStakerGold()` + instant `emergencyUnstake()` captures pending staker yield (JIT reward theft)

**Slug:** `ming`
**Chain:** BNB Smart Chain (chain ID 56), pinned block `141042287`
**Primary track:** `nft-gaming` (Gamified Mining)
**Verdict:** `EXTRACTABLE` / `HIGH`
**Finding class:** permissionless reward distribution with no time-weighting/min-holding; immediate exit path with only 10% burn; JIT reward capture (U-03/U-04/U-05/U-07, NFT-09).

## Protocol context / value at the pin

MING is a 25-tile, 60-second mining game on BSC. The relevant value-bearing contracts:

| Role | Address | Balance at block 141042287 |
|---|---|---|
| `GridMining` (current) | `0x50518bfb43d526F0342459cF92CB0AeC25D38Fd9` | 1.304202 BNB + 107.878 MING + 252 XAUT units |
| `Staking` (current) | `0x9515533189751237D92A77068a61D1D100ABd966` | 1.177948242172761597 MING staked; 1,608 XAUT units |
| `Treasury` (current) | `0x427992090a24122Df5b77b5cC259804af7Ad8844` | 0.013010 BNB; `stakerGoldHeld = 344` XAUT units (0.000344 XAUT, 6 decimals) |
| `MingRewardVault` proxy | `0xb007EF6EDEB3bBC3500D820acCE4476CC42188F8` | 954,353.2 MING reserve in Flap Token Dock |
| `MING` token | `0x35771285a60B2aA5d4f5AcB917cc019Ee1DF7777` | FlapDirectTaxToken clone; 1M fixed supply; 3% buy/sell tax |
| `MING/WBNB` pair | `0x14BaCB4C10578c6D561b22244b3f5bF0dF1764c8` | 20,410.9 MING / 10.6506 WBNB at block pin |

Chain prices used for USD math: BNB = $446.6969, XAUT (Tether Gold) = $3,564.0858875 (DefiLlama coins at the pin). MING is worth `10.650609 WBNB / 20,410.9439 MING = 0.000521810 BNB ≈ $0.2331`.

## Bug

`Treasury` accumulates the stakers' 1/90 share of each vault fee in `stakerGoldHeld`. Any address may call:

- `Treasury.pushStakerGold()` — permissionless; it approves `Staking` for `stakerGoldHeld` and calls `Staking.distributeYield(held)`.
- `Staking.distributeYield(uint256)` — onlyTreasury; it pulls XAUT from Treasury, measures `received`, and does `accYieldPerShare += received * 1e36 / totalStaked`.

`Staking` uses a standard accumulator with **no minimum holding time and no time-weighting**:

- `deposit(amount)` calls `_updateRewards(msg.sender)` first (for a new staker, `balance == 0`, so it returns immediately), then sets `userRewardsDebt[msg.sender] = accYieldPerShare` after recording the new balance.
- `claimYield()` calls `_updateRewards`, books `pendingRewards = balance * (accYieldPerShare - debt) / PRECISION`, and transfers XAUT immediately.
- `emergencyUnstake(amount)` returns 90% of the staked MING immediately and burns 10% to `DEAD`; there is no lockup or cooldown.

Therefore an attacker can stake own MING immediately before calling the permissionless `pushStakerGold()`, receive a pro-rata share of the entire `stakerGoldHeld` distribution, claim the XAUT, and exit the same block via `emergencyUnstake`. The 10% burn is the only cost; the distribution is ~4.5× the entire existing staked MING value at the pin, so the trade is positive-net even after the burn, AMM taxes and gas.

## Attack path

1. Attacker acquires MING with a small BNB amount on the MING/WBNB PancakeSwap V2 pair (route used in PoC: `0x10ED43C718714eb63d5aA57B78B54704E256024E`, path WBNB→MING, 3% buy tax + pair fee).
2. `MING.approve(Staking, amount)`; `Staking.deposit(amount)`. `totalStaked` rises from `1.177948242172761597` to `1.177948 + attackerStake`.
3. Attacker calls `Treasury.pushStakerGold()` (permissionless; `stakerGoldHeld = 344`). `Staking.distributeYield(344)` pulls 344 XAUT units and increases `accYieldPerShare` by `344e36 / totalStaked`.
4. Attacker calls `Staking.claimYield()`. Pending = `attackerStake * deltaAcc / 1e36` XAUT units; the XAUT transfer succeeds because the Staking balance (1,608 units before + 344 new) covers all pending claims.
5. Attacker calls `Staking.emergencyUnstake(attackerStake)`: receives 90% of MING instantly, 10% burned to `DEAD`; sells the remaining MING back to the pair (3% sell tax + pair fee).

The entire sequence is permissionless and can be bundled by an attacker contract in one transaction, so there is no keeper race.

## Before / after state (pinned fork, block 141042287)

PoC: `waves/wave_20/work/ming/fuzz/test/JitStakerGold.t.sol::testJitStakerGoldCapture` with the deterministic profitable size `bnbIn = 0.003 BNB` (optimal region from `testScanProfitCurve`; also fuzzed in `testFuzz_jitProfit`).

| Quantity | Before | After | Delta |
|---|---:|---:|---:|
| `Treasury.stakerGoldHeld` | 344 XAUT units | 0 | -344 |
| `Staking.totalStaked` | 1.177948 MING | ~1.177948 MING (attacker exited) | ~0 |
| `Staking.accYieldPerShare` | 363,662,063,322,076,301,133 | +distribution increment | increased |
| Existing staker pending yield | — | — | diluted by attacker share |
| Attacker MING staked | — | 5.561251385863521006 | — |
| Attacker XAUT | 0 | 283 units (0.000283 XAUT) | **+283 units ($1.0086)** |
| Attacker BNB (buy + sell round-trip) | 0.003 BNB spent | 0.002527855783210458 BNB returned | **-0.000472144216789542 BNB (-$0.2109)** |
| Attacker net USD before gas | — | — | **+$0.797731** |
| Estimated gas (1,210,535 gas × 0.05 gwei, BSC pin) | — | 0.00006052675 BNB ($0.0270) | net after gas **≈ $0.771** |

At this size the attacker owns `5.561251 / (5.561251 + 1.177948) = 82.52%` of the newly distributed 344 XAUT units → 283 units; the existing staker receives only 61 units instead of 344. The attacker can repeat the same atomic sequence for each future `pushStakerGold()` distribution (each Treasury vault-fee inflow adds new gold).

## Economics

- **Capital:** ~0.003 BNB (≈$1.34) of own capital; no flash loan required. The 0.003 BNB is fully spent on MING and recovered as 0.002528 BNB after the 10% emergency burn and MING's 3% buy + 3% sell taxes/AMM fees; net BNB cost $0.2109. Capital lockup is one block (same-transaction bundle), not 24h (`requestUnstake` path takes 24h but avoids the 10% burn).
- **Gross captured value:** 283 XAUT units = 0.000283 XAUT × $3,564.0859 = **$1.0086**.
- **Net before gas:** $1.0086 − $0.2109 = **$0.7977**.
- **Gas:** BSC gas price at pin 0.05 gwei; full PoC test gas 1,210,535 → 0.0000605 BNB = $0.0270. Net after normal gas ≈ **$0.77**. (At ≥~0.6 gwei gas the attack is gas-gated; BSC at pin is 0.05 gwei.)
- **Sensitivity / optimum:** `testScanProfitCurve` measured positive net USD for inputs 0.001–0.015 BNB (e.g., 0.001 BNB / 1.854 MING → 210 XAUT units, +$0.678; 0.002 → 261 units, +$0.790; 0.003 → 283 units, +$0.798; 0.015 → 330 units, +$0.123; 0.02 → -$0.217). Fuzz over 0.001–0.015 BNB in `testFuzz_jitProfit` requires positive net for every run.
- **Loss bearer:** pre-existing stakers (the `Staking` staker(s) with 1.177948 MING staked) lose their expected share of the 344-unit Treasury gold; attacker's burn of 0.556 MING and AMM taxes are real deadweight costs paid by the attacker and do not offset the victim loss.

## PoC / reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_20/work/ming/fuzz/` (Foundry 1.10.1, solc 0.8.3; no forge-std dependency for the MING PoC).

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_20/work/ming/fuzz
forge test --fork-url https://bsc-rpc.publicnode.com --fork-block-number 141042287 \
  --match-test "testJitStakerGoldCapture|testScanProfitCurve" -vv
```

Evidence log: `waves/wave_20/work/ming/fuzz/evidence/jit_deterministic.log` (shows `stakedBefore=1177948242172761597`, `stakerGoldHeldBefore=344`, `stakedMing=5561251385863521006`, `bnbDelta=-472144216789542`, `xautGainUnits=283`, `profitUsdE6=797731`). Fuzz: `evidence/fuzz_1000.log` (1000 runs on the deployed addresses at block 141042287). All calls are ordinary unprivileged calls from `address(0xBEEF)`; `vm.deal` only supplies the attacker's own BNB working capital. No protocol state is mocked or modified; fork executes deployed bytecode at the pinned block.

## Risks / caveats

- **Opportunity state:** The exact 344-unit `stakerGoldHeld` balance is one pending Treasury distribution. It is permissionless to push, and no keeper is required; if a third party pushes or claims it first, that specific balance is gone, but any future `receiveVault` fee inflow that arrives while `totalStaked > 0` creates the same opportunity. Attacker can bundle stake→push→claim→emergencyUnstake atomically, so this is not a race if they submit the bundle.
- **Tiny size:** Direct extractable USD is small (~$0.80 at pin) because only 344 XAUT units were pending. The rate scales with new Treasury gold inflow (1/90 of Treasury vault-fee BNB turns into staker gold) and is repeatable per distribution.
- **Assumptions:** `Treasury.pushStakerGold()` remains permissionless; `Staking.totalStaked() > 0`; MING/WBNB AMM liquidity remains sufficient for the ~0.003 BNB swap; gas price remains near the 0.05 gwei pin. If MING holders sell down totalStaked to 0, `pushStakerGold` reverts `NoStakers` and `receiveVault` routes no gold to stakers (`_stakerShare` returns 0).
- **Admin/privileged paths are not used:** owner is EOA `0x5771...`; guardian/Flap Guardian and beacons are admin-only. The PoC uses only `Staking.deposit`, `Treasury.pushStakerGold`, `Staking.claimYield`, `Staking.emergencyUnstake`, and PancakeSwap router calls.
- **Other protocol value reviewed and not the path:** GridMining/RewardVault reserve (954,353 MING in Flap Token Dock) is only releasable by GridMining at 1 MING per settled round and not directly drainable; GridMining's game is stalled at round 40002, with 107.878 MING + 252 XAUT + 1.304 BNB residual; legacy TRIAL/GNIM/DONTBUY stacks are included in `addresses/ming.json` and only hold 46-verse residual ETH/XAUT/trial-token dust with no comparable permissionless distribution path.
