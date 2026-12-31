# SunflowerSwap — V1 stake retroactive V2 reward-debt bypass / MasterChef SFR sweep

- **Verdict:** EXTRACTABLE (unprivileged external actor), confidence HIGH
- **Campaign:** remaining-defi-categories, Wave 39, Agent 22
- **Target:** `sunflowerswap` (queue rank 1941; DefiLlama category Farm, track `farm-leverage`)
- **Primary chain:** Ethereum mainnet (live deployment discovered by lineage; DefiLlama currently lists only Moonbeam)
- **Pinned block:** Ethereum `26726755` (BLOCKPI archive RPC; timestamp 1798435931; block hash `0xf709f918ca2f2901a5f4cf2556b4d3c5a4b3d2ff68166a523178be5e26528d04`)
- **Secondary chain:** Moonbeam (chain ID 1284) — halted/frozen at block `16796699` (2026-08-10 11:36:12 UTC); contracts readable but no transactions possible. Contains an additional uncapped-mint bug that is not currently extractable because the chain is permanently halted.

## 1. Contracts (Ethereum mainnet, verified source via Etherscan V2)

| Role | Address | Evidence |
|---|---|---|
| V2 MasterChef (`SunflowerMainV2`) | `0x8E678b655A6b6e7f31747557a6a90A529B67A990` | Verified source `SunflowerMainV2` solc 0.6.12; holds all V2 LP/PCC (~$84.4k at pin) |
| V2 reward token (`SunflowerToken` SFR) | `0x8ab98C28295Ea3BD2DB6aC8b3CA57A625C054BD1` | Verified source; owner = V2 MasterChef; totalSupply 36,362.034 SFR; pool markets SFR/WETH, SFR/PCC, SFR/ROSE |
| V1 MasterChef (`SunflowerMain`) | `0x85FfB40D73759E7268C1ddE27E02AdC53BeE6873` | Verified source; created by deployer `0xdd5b...` at block 11184329; holds 422,249.27 PCC + 25,884.20 V1 SFR + old LP dust |
| V1 reward token (`SunflowerToken` SFR v1) | `0xe05eA68a9F757c72aCDCBAf061a2206ba9A63F0b` | Verified source; owner = V1 MasterChef; illiquid (no V1 SFR DEX pair) |
| PCC token (`Practical Official`) | `0xed6b0dC3AA8dE5908aB857a70Cb2Ff657d9b6C5d` | 18-dec ERC20 (2019; unverified; standard balance/allowance, no transfer hooks); V1 pool3 / V2 pool2/pool3 LP token |
| V2 factory | `0xA40ec8A93293A3179D4b544239916C1B68cB47B6` | Verified UniswapV2Factory; 15 pairs |
| V1 factory | `0xdCe5F03Ec47910539F9d36D9322a9811e30e5bb9` | Verified UniswapV2Factory; 3 pairs |
| V2 router | `0xB9Ae860bAf9D2708F616c226A13303C5abA5c513` | Verified UniswapV2Router02 (factory 0xa40e) |
| V1 router | `0xDBb451fbF9fc47fBb5b9C6B1C1C8C99DDf4a4BF4` | Verified UniswapV2Router02 (factory 0xdce5) |

Full lineage (18 deployer creations, 3 token generations, bars/makers, 18 pairs) is in
`research/campaigns/remaining-defi-categories/addresses/sunflowerswap.json` and
`work/sunflowerswap/recon/final_state.json`.

## 2. Bug

`SunflowerMainV2` pool 3 (PCC, `allocPoint=2000`, `lock=true`) extends rewards to legacy V1
stakers through an external balance read:

```solidity
function getAmountV1(address _account) public view returns (uint256) {
    if (sunflower.totalSupply() >= halfPeriod && poolInfo[3].allocPoint == 0) return 0;
    return sunflowerMainV1.userInfo(3, _account); // V1 Amount, dynamic, not snapshotted
}
```

`deposit()` / `withdraw()` for pool 3 compute pending rewards as:

```solidity
uint256 userAmount = user.amount;
if (_pid == 3) userAmount = userAmount.add(getAmountV1(msg.sender));
uint256 pending = userAmount.mul(pool.accSunflowerPerShare).div(1e12).sub(user.rewardDebt);
if (pending > 0) safeSunflowerTransfer(msg.sender, pending);
// ... then user.rewardDebt = userAmount.mul(acc).div(1e12);
```

`rewardDebt` is only set from the *current* `acc` at the attacker's first V2 interaction.
An attacker who deposits PCC into V1 pool 3 (ordinary `deposit(3, amount)` on V1) gets
`getAmountV1(attacker) = A` in V2, with `user.rewardDebt == 0`. Calling
`V2.deposit(3, 0)` then computes:

```
pending = A * accSunflowerPerShare / 1e12 - 0
```

which includes the **entire historical `accSunflowerPerShare` of pool 3** times the new V1
stake, although the attacker was not staked during any of that history. `safeSunflowerTransfer`
caps the transfer at the MasterChef's entire SFR balance, so the attacker receives **all
unclaimed SFR held by the MasterChef across all pools** (pool 3's historical accrual is
far larger than any realistic MC balance).

`emergencyWithdraw(3)` completes the loop: it requires the pool unlock
(`sunflower.totalSupply() >= halfPeriod`, true: 36,362 >= 10,000), transfers
`user.amount` (zero is allowed), and sets `user.amount = 0; user.rewardDebt = 0`. The V1
stake is untouched, so `getAmountV1(attacker)` is still `A`. The attacker can therefore:

1. call `V2.massUpdatePools()` (permissionless) to mint all elapsed rewards for all active
   pools into the MasterChef;
2. call `V2.emergencyWithdraw(3)` to reset `rewardDebt` to zero;
3. call `V2.deposit(3, 0)` to sweep the MasterChef's entire SFR balance;
4. recover the V1 PCC principal with `V1.withdraw(3, A)`.

No V2 principal is required (`user.amount` can remain 0). All rewards minted to the
MasterChef — including rewards of other pools and other stakers — can be swept repeatedly.

Additional state inconsistency (same root cause family): `emergencyWithdraw` also does
not decrement `pool.totalAmount`, so pool share accounting overstates LP supply after any
emergency withdrawal, diluting future rewards (theft-adjacent griefing; secondary to the
sweep above).

## 3. Exploit path (before → after)

At pinned Ethereum block 26726755:

- V2 MasterChef: `totalSupply()` of SFR = `36362034389201697223156`; `poolLength=9`;
  `totalAllocPoint=25500`; active pools with `lpSupply>0`: pools 0,2,3,4,6,7, total
  allocation 12,250/25,500. `sunflower.balanceOf(MasterChef)=0` at pin, but
  `massUpdatePools()` permissionlessly mints all rewards accrued since each pool's
  `lastRewardBlock`.
- V1 MasterChef holds `422249265779421432882323` PCC in pool 3.
- V2 pool 3 `accSunflowerPerShare = 1399349859` (1.399e9 raw; pending = `A * 0.001399`).
  With `A >= 100,000 PCC`, attacker's computed pending is ~140 SFR, far above any normal
  single-update MasterChef SFR balance.

PoC sequence (Foundry fork test `work/sunflowerswap/fuzz/test/SunflowerSwapExploit.t.sol`):

1. Attacker obtains PCC (router `0xB9Ae...` WETH→PCC swap; 0.5 WETH yields 213,062.5 PCC).
2. Attacker approves V1 and calls `V1.deposit(3, pccAmt)` → `V2.getAmountV1(attacker) = pccAmt`.
3. Simulate 100,000 blocks (~14 days) of waiting (no capital needed while waiting; swap/
   deposit can be done after the wait).
4. `V2.massUpdatePools()` mints rewards across active pools to the MasterChef:
   `sunflower.balanceOf(MC)` becomes `84.482437447058823524 SFR`.
5. `V2.deposit(3, 0)` pays the attacker **all 84.482437 SFR**; MC SFR balance becomes 0.
   Control test with a fresh V2 staker (`10,000 PCC` deposited into V2 directly) confirms a
   normal V2 staker cannot claim the historical acc (`gained < mcBal`, MC balance remains).
6. Attacker calls `V1.withdraw(3, pccAmt)` (unlocked: totalSupply 36,362 >= halfPeriod
   10,000), recovering all PCC. Then sells PCC and stolen SFR through the router.

Repeated sweeps: after re-depositing PCC into V1 and calling `V2.emergencyWithdraw(3)`
then `V2.deposit(3, 0)`, the next accrual is swept again (test proves a second sweep
equals the new MC balance).

## 4. Economics

At pin (Ethereum block 26726755, prices from pair reserves / DefiLlama coins API):
- WETH ≈ $1,556.01; USDT ≈ $0.9991.
- SFR/WETH pair `0x28f7...` reserves 28,834.10 SFR vs 19.8385 WETH ⇒ SFR ≈ **$1.0706**.
- PCC/WETH pair `0xB8c8...` reserves 2,299,942.48 PCC vs 4.88265 WETH ⇒ PCC ≈ **$0.003303**.
- V2 MasterChef holds ~**$84,400** of LP tokens/PCC (pool 0 $4.4k, pool 1 $10.9k, PCC
  $15.1k, pool 4 $41.3k, pool 5 $40, pool 6 $2.6k, pool 7 $9.9k). V1 holds ~$1.4k PCC
  plus illiquid V1 SFR.

Reward emission to users across active pools:
`blockReward 0.001953 SFR/block × 0.9 × (12,250/25,500) = 0.0008443 SFR/block`
(≈ 2,218 SFR/year at current schedule, ≈ **$2,375/year**; remaining supply to
maxSupply 60,000 is 23,638 SFR, the attacker can take 100% of future MasterChef user
emission as it is minted). Note pool 8 (allocPoint 13250) is dead because its
`lpToken = address(1)` and `safeTransferFrom` reverts (`isContract` check).

Concrete fork PoC at pin (test `test_exploit_realistic_economics`):
- 0.5 WETH → 213,062.501 PCC; round-trip PCC→WETH returned 0.497281 WETH
  (loss 0.002719 WETH = $4.23, 0.3% swap fees + price impact).
- Waiting 100,000 blocks (≈14 days at 12 s/block; **no capital locked during the wait**
  because the sweep is done in one transaction at the end) minted 84.482437 SFR.
- Selling 84.482 SFR into SFR/WETH returned 0.057783 WETH (~$89.9).
- Net WETH: **0.555064 − 0.500000 = +0.055064 WETH ≈ +$85.7** (before gas).
- Gas: the exploit path is ~1.2–1.6M gas; at 0.74 gwei (Ethereum gas price at pin) that
  is ≈0.0010–0.0012 ETH ≈ **$1.6–$1.9**, leaving positive net. Break-even with gas is
  ~1–2 days of emission (e.g. 10,000 blocks ≈ 1.4 days mints ~8.4 SFR ≈ $9) with a
  small ~6,000 PCC position (~$20, recoverable within the same tx). Capital at risk is
  only the PCC purchase for the duration of the transaction; `V1.withdraw(3,A)` recovers
  the entire principal after the sweep.
- Risk/limits: SFR/WETH pool `0x28f7...` has ~19.84 WETH (~$30.9k) in liquidity, so
  realizing very large accumulated SFR (e.g. 1,000+ SFR) incurs meaningful slippage;
  repeated sweeps at ~daily/weekly cadence realize near $1.06/SFR. `devaddr` receives
  10% of each mint (`updatePool` mints 10% to `0xDE123...` and 90% to the MasterChef);
  the attacker cannot take dev share.

## 5. Moonbeam (same target, secondary chain)

Moonbeam chain halted 2026-08-10 11:36:12 UTC at block 16796699 (wind-down from
2026-07-03; maintenance 2026-08-01; all three Moonbeam networks stopped; GLMR migrated
to Base; smart contracts did not migrate). RPC `https://moonbeam.api.onfinality.io/public`
serves the frozen state. Addresses from DefiLlama adapter history/current registries:

- MasterChef proxy `0x1b9df08EF60800D2B7b8a909589246e18E809797` (impl
  `0xb18c07691420b5df2de9155ce1073b97f40b4bd7`, admin `0xeb7dc318...` owner EOA
  `0x7149E1CEE10C05BaC8082d545b50D5cFb6c5E7D7`) — Solarbeam-SolarDistributor fork.
- SUNF token `0xE3434D4D7Fa39B9e1a004C0e53fa3b565aEE493D`, maxSupply 150M, totalSupply
  149,993,884.807 SUNF; minter[MasterChef]=true; `mint` has **no maxSupply cap** (`eth_call`
  mint from MC for 1e36 succeeds; `maxSupply()` is just a constant).
- Factory `0xf6c49609e8d637c3d07133e28d369283b5e80c70` (5 pairs; MasterChef holds
  121,465.15 SUNF/WGLMR LP, 227.34 USDC/WGLMR LP, 98.48 USDC/BUSD LP, 39.84 USDC/SUNF LP
  ≈ $0.88k at pin).
- `updatePool` would compute `solarReward = gap × 75e18 × allocPoint / totalAllocPoint`
  from stale `lastRewardBlock` (1.3–4.0M) at block 16.8M → ~837M SUNF minted in one call
  (exceeds the 150M `maxSupply` because `mint` does not enforce it). On a live chain an
  attacker could stake LP, call `updatePool`, and claim/sell the overmint. **Not currently
  extractable** because the Moonbeam network is permanently halted and no transaction can
  be included; no migrated contract exists on Base.

## 6. PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_39/work/sunflowerswap/fuzz/`
  - `test/SunflowerSwapExploit.t.sol`:
    - `test_pinned_state()`
    - `test_control_fresh_v2_staker_no_retroactive_reward()`
    - `test_exploit_v1_stake_sweeps_all_masterchef_rewards()`
    - `test_exploit_realistic_economics()`
    - `testFuzz_v1StakeSweepsRewards(uint256,uint256)`
- Run:
  `forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26726755 --fuzz-runs 1000 --threads 1 -vv`
- Local logs: `work/sunflowerswap/evidence/poc_local.log`; CI attempt run `52242475370`
  failed to start because GitHub Actions billing/spending limit ("The job was not started
  because recent account payments have failed or your spending limit needs to be increased").
- Recon/state evidence: `work/sunflowerswap/recon/final_state.json`,
  `factory_pairs.json`, `deployer_txlist.json`, `SolarDistributor.sol`, `mb_impl_yul/`.
