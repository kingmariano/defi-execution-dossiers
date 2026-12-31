# Fan App Perps — shared Fan App / fan.fun Keys `claim()` duplicate-subscriber decay-fee extraction

- **Target:** `fan-app-perps` (Fan App Perps), DefiLlama category `Interface`, primary track `services-tools`, queue/audit rank 2773, parent `parent#fan-app`.
- **Chain:** HyperEVM (Hyperliquid L1 / chain 999), block **55181491** pinned (timestamp 1798534159, gasPrice 111,933,341 wei).
- **Shared family contract:** `0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44` (Keys; 22,858-byte immutable verified runtime keccak `0xfc5cbb91f4ea6230f6701e67725990200adb54657c708ce5241a8b488c6d9a54`; deployer/owner/feeDestination `0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e`, EOA nonce 1, sole CREATE; no proxy). HYPE balance at pin **426.703293333333440708 HYPE** (`0x1721b2a08406a578c4`).
- **Target-specific on-chain artifact:** builder-fee recipient EOA `0xbbbbbbe4126c0bbc6a209faa60b67f17b10dea86` (code 0 and nonce 0 on Ethereum, Arbitrum, Base, Optimism, BSC, Polygon, HyperEVM; HyperCore account user role, referral code `FANAPP`, 33 referrals, builderRewards 4,933.658 / unclaimedRewards 5,449.519; no contract path). Fan App Perps/Spot are interfaces routing trades through Hyperliquid; the brand's sole value-holding contract is Keys (`fan.fun` sibling DefiLlama slug, already indexed as wave 11 **EX-51**). Parent should treat this dossier as the per-target shared-family positive finding and dedupe with EX-51 if keeping one EX per contract.
- **Not the target's own bug?** The interface has no contract/proxy/router/escrow; the only unprivileged value-extraction surface in the Fan App/fan.fun family is the shared Keys contract. Per the campaign rule that a positive-net secondary finding must be promoted to EXTRACTABLE (or shown non-realizable), it is promoted here rather than reported as a false off-chain-only negative.

## Bug
`Keys.claim(address creator, address[] calldata subscribers)` (source `Keys.sol` lines ~146–226) takes an arbitrary caller-supplied `subscribers[]` list without deduplication. In the first loop it decays each listed subscriber's keys and sums `totalRemainingKeys += subscriber.balance` per array entry (including repeated copies). In the second loop it pays every entry with `subscriberRemainingKeys[i] > 0`:

```solidity
uint256 subscriberFee = (subscriberFeeAmount * subscriberRemainingKeys[i]) / totalRemainingKeys;
(bool ok,) = subscribers[i].call{value: subscriberFee}("");
```

A caller holding a single valid key (`balance == 1`) can append their own address `N` times. Each duplicate has `subscriberRemainingKeys[i] = 1` and each is paid `floor(subscriberFeeAmount / (R + N))`, so the attacker receives `N/(R+N)` of the decayed subscriber fee instead of the fair `1/(R+1)`. `subscriberFeeAmount = totalDecayedValue * 1000 / 10000` (10% of the value of all decayed keys), and `totalDecayedValue = getSellPrice(creator, totalDecayedKeys)` uses the pre-decrement `totalSupplies[creator]`. No role, signature, allowlist, uniqueness check, or binding between `subscribers[]` and actual holders exists.

## Path
1. Pick any creator with `unlockedBuys[creator] == true` and at least one subscriber with `periodsElapsed > 0` (creator `0x6159fbe050Ca486bB0b09406240b13b73E9A4B1E` qualifies at pin: unlocked=true, totalSupplies=25, creator balance 12 / lastPurchase 1797863086 / valid 5; `0xfB3001B626fa349ec68b70DEFeDAc53DE24f9d33` balance 12 / lastPurchase 1797863204 / valid 5; 7 decayed each = **14 decayed keys**).
2. Attacker buys 1 key: `buyKeys(creator, 1)` costs `getBuyPriceAfterFee` = 1,170,000,000,000,000 + 23,400,000,000,000 = **1,193,400,000,000,000 wei** (0.0011934 HYPE), raising supply to 26.
3. Attacker calls `claim(creator, [creator, fb30, attacker × N])`. Claim decays 14 keys; `totalDecayedValue = getSellPrice(creator,14)` at supply 26 = **15,773,333,333,333,300 wei**; protocol fee 10% = 1,577,333,333,333,330 (adjusted -1 sent = 1,577,333,333,333,329); subscriber fee 10% = 1,577,333,333,333,330; creator amount 12,618,666,666,666,640. `totalRemainingKeys = 5 + 5 + N`; attacker receives `N * floor(subscriberFeeAmount/(10+N))`.
4. `totalSupplies[creator]` becomes 25 + 1 − 14 = **12**.

## Before/after state at pinned block 55181491
- Before: `totalSupplies[creator]=25`; creator balance 12, lastPurchase 1797863086, valid 5; fb30 balance 12, lastPurchase 1797863204, valid 5; attacker holds 0 keys and 10 HYPE test balance. Contract HYPE balance 426.703293333333440708.
- After (N=80 duplicates, PoC `test_duplicateClaim_current_pin`): attacker pays 1,193,400,000,000,000 wei; receives **1,402,074,074,074,000 wei** subscriber fee; gross net **+208,674,074,074,000 wei** (0.000208674 HYPE ≈ $0.0144 at ~$68.9/HYPE); `totalSupplies` becomes 12; attacker retains 1 valid key (mid-period unsellable), creator/fb30 each retain 5 valid keys.
- Gas math at pin: buyCallGas 324,008 + claimCallGas 1,631,782 + 21,000 intrinsic + 30,176 calldata estimate = **2,006,966 gas** × 111,933,341 wei = **224,646,409,653,406 wei**; net after gas at this exact pin = **−15,972,335,579,406 wei** (≈ −$0.0011 at N=80). The contract is immutable and decay accrues daily; after **one more daily decay period** (8 decayed keys per holder = 16 total), the same N=80 attack projects gross +435,690,909,090,880 wei and **net-after-gas +210,894,956,493,898 wei** (0.000210895 HYPE ≈ $0.0145; local `vm.warp` +1 day diagnostic; `evidence/next_day_projection.txt`). A historical live exploit tx `0xa8b6f478acf4a9f1f45c694aacde8b6270a0c493a209b29d49828da7a88849e7` at block 54504488 already showed net positive after gas (~$1.18) using 1,695 duplicate entries while supply was 165. The trigger/gate is therefore **timing (decay accrual) at current pin** and/or picking a creator with a larger decayed pool; gross extraction is positive immediately.

## PoC / reproduction
- Harness: `research/campaigns/remaining-defi-categories/waves/wave_56/work/fan-app-perps/fuzz/`
- Test file: `research/campaigns/remaining-defi-categories/waves/wave_56/work/fan-app-perps/fuzz/test/FanAppFamilyExploit.t.sol`
- Command (GitHub Actions CI run `52486796513`, job `familyfuzz4`, artifact `waves/wave_56/work/fan-app-perps/ci-artifacts/run-52486796513/`, success):
```
forge test --fork-url "$HYPEREVM_RPC" --fork-block-number 55181491 --fuzz-runs 1000 -vv
```
- Results: 5/5 PASS. `test_duplicateClaim_current_pin` (gross +208,674,074,074,000 wei; buy 324,008 + claim 1,631,782 gas), `test_fairVsExploit_control` (single-entry claim is net-negative, duplicates flip to positive), `testFuzz_duplicateFeeCapture` **1000/1000 runs** over copies 32..120 all net-positive pre-gas and above fair share, `test_knownPositive_mockVulnerable` (intentionally naive payout vault drained by duplicate entries — harness control fires), `test_state_pinned` (deployed code/runtime state assertions).

## Risks
- Current-pin net-after-gas is slightly negative until the next decay period because only 14 keys have decayed; the bug is live and historical extraction was profitable after gas. Value at risk is the contract's 426.70 HYPE balance plus future decay flows; subscriber-fee pool per claim is 10% of decayed value.
- Owner `0x25b652...` (EOA, privileged) can change fee percents/destination or zero `decaySubscriberFeePercent`, so a fix/mitigation is owner-dependent; not an unprivileged avenue.
- Shared contract is also the `fan.fun` SoFi target; wave 11 already recorded **EX-51** for the same live bug. This dossier adds fresh pinned current-state evidence, gas curve, 1000-run deployed-code fuzz, and per-target result coupling for Fan App Perps/Spot.
