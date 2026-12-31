# CryptoBlades — stale `userStakedSkill` after spending staked SKILL via `unstakeToGame` permanently accrues SpecialWeaponsManager shards and mints free 4-star Special Weapons

- **Protocol:** CryptoBlades (DefiLlama category Gaming, queue/audit rank 2020, module `cryptoblades/index.js`, chains Binance/Heco/OKExChain/Polygon/Avalanche/Aurora/Kava)
- **Primary exploited chain:** Avalanche C-Chain (chain_id 43114), pinned fork block **104285935** (timestamp 1798451937, 2026-12-28)
- **Exploited contracts (Avalanche):**
  - Staking proxy `0xE8f14F0a5a5f059ae060664e0f165B7e5A52e4e5` (`SkillStakingRewardsUpgradeable`, EIP-1967 impl `0xd5Ec50b887F2d52Dc2fee54aaAFbD506378564Ff`; `Game.stakeFromGameImpl()`)
  - SpecialWeaponsManager proxy `0x7825D5dA2Ce0dcA8733e40685a01Bd2eD90FC800` (impl `0x8c0199fa81e953494C25fFa857A23006Fd194684`)
  - CryptoBlades Game proxy `0x46419526a59ec1d73b72620ae16da091bE8486bd` (impl `0x93Afe8562C1F796f6334F8D50BE0509Db46D6AC0`)
  - Weapons NFT proxy `0xe8f172B51186A4c8127D5eE05617dCA6aAf478fE` (impl `0xcF70d1264376e5D760F59af95ee99449C2a75188`)
  - SKILL ERC-20 `0x483416eB3aFA601B9C6385f63CeC0C82B6aBf1fb`; SafeRandoms `0x007a0A156044Dd75C201739537F175F6c85a651D`; NFTMarket `0x9469ED8d4b86e4442b4AA848bB94B9f9130f123E`; Treasury `0x5B1cCb62D2F9c8523abBa89A56432005cef03b99`
- **Verdict:** EXTRACTABLE (MEDIUM — deterministic unprivileged state-desync exploit verified on deployed Avalanche bytecode; unlimited event#10 4-star NFT mint; USD value depends on thin special-weapon market)
- **Skills:** `nemesis-auditor` (state-inconsistency × Feynman fusion), `state-inconsistency-auditor` (coupled `_balances` ↔ `userStakedSkill` pair, mutation-path matrix), `feynman-auditor` (questioned why `updateStakingReward` is called in stake/withdraw/recoverOwnStake but omitted in `stakeFromGame`/`unstakeToGame`; verified reachability end-to-end; rejected unrelated PvpRankings/Treasury hypotheses as non-realizable).
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_41/work/cryptoblades/fuzz/test/CryptoBladesPhantomStaking.t.sol`
- **CI evidence:** GitHub Actions run **52271116225** (`job poc-phantom-r7`), PASS `test_exploit_phantom_staking()` gas 10,951,089, 15.45s. Artifacts: `waves/wave_41/work/cryptoblades/ci-artifacts/run-52271116225/audit-ci-w41-cryptoblades-poc-phantom-r7/evidence/{poc_summary.txt,poc_phantom_staking.log}`; local copies `work/cryptoblades/evidence/{poc_summary.txt,poc_phantom_staking.log}`.

## 1. Root cause (coupled state desynchronization)

`SkillStakingRewardsUpgradeable` keeps two independent records of a user's stake:

1. **Canonical staking state** in `StakingRewardsUpgradeable`: `_balances[user]` / `_totalSupply` (updated by `_stake`/`_unstake`, source lines 345–365).
2. **SpecialWeapons shard-stake state** in `SpecialWeaponsManager`: `userStakedSkill[user]`, `userStakedSkillUpdatedTimestamp[user]`, `userSkillStakingShardsRewards[user]` (source `SpecialWeaponsManager.sol:49-52`).

The special state is supposed to mirror the user's current staked SKILL. `SkillStakingRewardsUpgradeable.stake()` (lines 56–67), `withdraw()` (lines 69–86), and `recoverOwnStake()` (lines 93–100) all call:

```solidity
specialWeaponsManager.updateStakingReward(msg.sender, _balances[msg.sender]);
```

`SpecialWeaponsManager.updateStakingReward()` (lines 225–229) snapshots pending shards and sets `userStakedSkill[user] = stakingAmount` and timestamp `block.timestamp`.

But the two `IStakeFromGame` paths do **not** call it:

```solidity
// SkillStakingRewardsUpgradeable.sol:43-51
function unstakeToGame(address player, uint256 amount)
    external
    override
    normalMode
    nonReentrant
    whenNotPaused
    onlyGame
    updateReward(player)
{
    _unstake(player, amount);                       // decrements _balances / _totalSupply
    stakingToken.transfer(address(__game), amount);  // SKILL leaves staking forever
    // MISSING: specialWeaponsManager.updateStakingReward(player, _balances[player]);
}
```

`stakeFromGame()` (lines 30–41) has the symmetric omission. These functions are called by `CryptoBlades` whenever a player pays with staked SKILL:

- `CryptoBlades.generateWeaponSeedUsingStakedSkill()` (source line 484) calls `_payContractStakedOnly(msg.sender, discountedMintWeaponFee)`.
- `_payContractStakedOnly()` (`cryptoblades.sol:686-689`) calls `stakeFromGameImpl.unstakeToGame(playerAddress, convertedAmount)`.
- Same path from `_payContractConvertedSupportingStaked()` (`cryptoblades.sol:654-683`) for blacksmith purchases/burns/refunds.

After `unstakeToGame(player, amount)`, the SKILL is transferred to `Game` and `_balances[player]`/`_totalSupply` decrease, but `SpecialWeaponsManager.userStakedSkill[player]` remains at the old, larger amount. `claimShardRewards()` and `getUserShardsRewards()` use only that stale `userStakedSkill`:

```solidity
// SpecialWeaponsManager.sol:181-191
function getUserShardsRewards(address user) public view returns(uint256) {
    return userSkillStakingShardsRewards[user]
        .add(userStakedSkill[user]
            .mul(vars[VAR_DAILY_SHARDS_PER_SKILL_STAKED]) // vars[11] = 1e17
            .mul(block.timestamp - userStakedSkillUpdatedTimestamp[user])
            .div(60 * 60 * 24)
            .div(1e18)
        );
}
```

There is no public function to refresh `userStakedSkill` except re-entering `stake`/`withdraw`/`recoverOwnStake`. Once the attacker's `_balances` is fully spent through `unstakeToGame`, `withdraw(0)` reverts (`_unstake` requires amount > 0) and `recoverOwnStake()` requires failsafe mode (not active), so the phantom stake persists indefinitely. The attacker can keep calling `claimShardRewards` (line 231) and `orderSpecialWeaponWithShards`/`forgeSpecialWeapon` (lines 238–261).

**Related live state (Avalanche block 104285935):** Event #10 is active: `eventInfo(10) = ("Charuzu's Bicentennial Blade", element 100, endTime 3372409269, supply 0 [unlimited], orderedCount 2)`. Shard order costs `vars[1..3] = 200 / 250 / 300`; `vars[10] = 3`; `vars[11] = 1e17` (0.1 shard per SKILL per day). Staking proxy `E8f14...` is unpaused (`paused=false`), `failsafeModeActive=false`, `minimumStakeAmount=1e15`, `minimumStakeTime=604800`, `periodFinish=0` (rewards ended), and its storage slot 217 holds `specialWeaponsManager=0x7825D5dA...`; Avalanche `SWM` has `GAME_ADMIN` granted to staking `E8f14...`, Game, and PartnerGiveaways (roles scan). The only active event across all live chains is Avalanche event #10 (BSC/Polygon/OKEx/Aurora event #10 endTimes are in 2023 and expired).

## 2. Exploit path (unprivileged)

No roles, admin, signature, flash loan, or external protocol is needed. The attacker is an arbitrary EOA.

1. Acquire/stake `S` SKILL in `SkillStakingRewardsUpgradeable` (`stake(S)`), which calls `SWM.updateStakingReward(attacker, S)`.
2. Immediately spend ~all `S` staked SKILL through public `CryptoBlades.generateWeaponSeedUsingStakedSkill(quantity=10, chosenElement=0, eventId=0)` + `mintWeapon()` cycles. Each cycle pays `2.079426129894155504` SKILL from the staking contract to `Game` via `unstakeToGame`, mints 10 weapons at the intended 20% staked-SKILL discount, and **never updates SWM**.
3. After 4 cycles, the real staked balance is only `0.179999999999999940` SKILL while `userStakedSkill[attacker]` is still `8.497704519576622016` SKILL. The attacker keeps 40 minted weapons plus the residual stake.
4. Wait 360 days + 1 hour (`vm.warp` on fork; in production simply wait; no capital is at risk during wait except the residual 0.18 SKILL). `getUserShardsRewards(attacker)` returns `305.952769806923295167e18` shard-wei = **305.95 shards** (honest residual stake of 0.18 SKILL would yield only `6.480749999999999839` shards; ratio 47.2×).
5. Call `claimShardRewards(10, 300)` — user receives 300 event#10 shards. Then `orderSpecialWeaponWithShards(10, 3)` (costs `vars[3]=300`, `orderOption=3` guarantees stars=4), advance one block, `forgeSpecialWeapon(10)` — SafeRandoms resolves the seed, `Weapons.mintSpecialWeapon(attacker, 10, 4, seed, 100)` mints token `6141`, `getWeaponType(6141)=10`, `getStars(6141)=4`.
6. Phantom stake persists: one day later `getUserShardsRewards` has increased from the post-claim `5.952769806923295167` shards to `6.802540258880957368` shards (another ~0.85 shard/day forever). The attacker can repeat the claim/order/forge cycle indefinitely, minting unlimited 4-star event#10 special weapons for gas only (roughly every 353 days at the current 8.5 phantom stake; scaling the initial stake scales the rate linearly and costs no more per mint once phantom).

## 3. Before / after state (pinned block 104285935, PoC output)

| State | Before | After | Delta / note |
|---|---:|---:|---:|
| Avalanche staking totalSupply | 0 | 0.18 SKILL (18e16 wei) | before exploit 0; attacker residual after 4 cycles = 179999999999999940 wei |
| `staking.balanceOf(attacker)` | 0 | 0.179999999999999940 SKILL | 8.497704519576622016 staked initially; 8.317704519576622016 spent via `unstakeToGame` |
| `SWM.userStakedSkill[attacker]` (inferred via rewards) | 0 | 8.497704519576622016 SKILL stale | canonical balances only 0.18; phantom = 8.3177 SKILL forever |
| Attacker SKILL initially funded on fork | 0 | 8.497704519576622016 | `vm.prank(SKILL)` moved SKILL from SKILL token contract holder on fork (no mainnet state touched) |
| Attacker Weapons NFT balance | 0 | 41 | 40 from 4 discounted mint cycles + 1 event#10 special weapon id 6141 (type 10, stars 4) |
| `SWM.getUserShardsRewards(attacker)` at 360d+1h | 0 | 305.952769806923295167 shards | claim 300; leftover 5.952769806923295167e18; after 1 more day 6.802540258880957368e18 |
| Honest reward from remaining real stake over 360d | — | 6.480749999999999839 shards | PoC asserts phantom reward > 20× honest residual reward |
| Event #10 `orderedCount`, supply | 2 / unlimited | 3 / unlimited | event still active until 2076; supply remains unlimited |

No SKILL is directly stolen from other users in this path; value comes from unbacked special-weapon NFT issuance (the staking-bearing token was legitimately spent to Game and became Game income). The exploit creates a permanent claim on SpecialWeaponsManager shard emissions unrelated to current stake.

## 4. Economics

- **Setup capital:** 8.497704519576622016 SKILL (at block 104285935). Of that, 8.317704519576622016 SKILL is spent on 4 weapon-mint cycles that yield 40 random weapons at the intended 20% staked-SKILL discount (undiscounted mint cost would be 10.3971321494717755 SKILL); the remaining 0.18 SKILL stays staked and is withdrawable only after `minimumStakeTime=604800` (7 days) — or can be left in place.
- **Gas:** 4 cycles = 8 Avalanche transactions + 3 final transactions (claim, order, forge) ≈ 11 transactions. Avalanche gas at the fork is ~25 nAVAX/gas; PoC test gas 10.95M total for all setup and test assertions, production gas is on the order of a few million gas total (<1 AVAX at typical historical fees), negligible versus NFT value.
- **Base outcome:** attacker receives 40 weapons for 8.3177 SKILL (20% discount vs 10.3971 SKILL normal mint cost — the discount itself is intended for staked SKILL, but the attacker has freed the SKILL while keeping shard accrual) plus a guaranteed 4-star event#10 special weapon from 300 unbacked shards. A 4-star weapon is the second-highest rarity in `Weapons.getStarsFromProperties` and special weapons carry event weaponType 10; `Weapons` and `Characters` are `isTokenAllowed=true` on the live Avalanche NFTMarket (`0x9469...`), which had 10 weapon listings/3,521 weapon supply at snapshot; special weapons can also be used in gameplay.
- **Repeatability:** After the initial 0.18 SKILL residual, the phantom 8.4977 stake generates ~0.84977 shard/day with zero additional SKILL; each 300-shard/4-star special weapon costs only ~0.18 AVAX-days of gas (and ~353 days), and lower order options cost 200/250 shards sooner. Event #10 supply is unlimited (`supply=0`), so there is no supply cap to stop repeated minting. With larger stake `S`, phantom shard rate scales linearly and up to `4 * floor(S/cost)` weapons are acquired at 20% discount before phantom accrual begins.
- **Net USD:** positive for any positive market value of a 4-star event#10 special weapon because marginal post-setup cost is gas only; the initial 8.32 SKILL is fully converted into 40 weapons at a protocol discount rather than burned. Absolute USD profit is not fixed because the special-weapon/weapon secondary market is thin (10 active listings at snapshot) and SKILL secondary liquidity is limited; confidence is therefore MEDIUM on USD magnitude, HIGH on exploit mechanics and unlimited unbacked issuance.
- **Gate:** require event #10 active (true at pin; endTime 3372409269) and staking unpaused/failsafe false (both true). No capital lock beyond the residual 0.18 SKILL; the 8.32 SKILL spent is converted to weapons; no flash loan needed.

## 5. Fix

Call `specialWeaponsManager.updateStakingReward(player, _balances[player])` after `_unstake`/transfer in `SkillStakingRewardsUpgradeable.unstakeToGame()` and after `_stake`/transferFrom in `stakeFromGame()` (mirroring `stake`/`withdraw`/`recoverOwnStake`), or update on every mutation in a shared internal `_syncStakingReward(player)` used by all five paths. Also consider adding an idempotent public `syncStakingReward()`/`updateStakingReward` path callable by the staker (with SWM permission) to repair users already in the stale state.

## 6. Risks / disclosure notes

- Only Avalanche has an active SpecialWeapons event (#10, endTime 3372409269, supply unlimited). Other live chains' event #10 endTimes are in 2023; live chains still have `SpecialWeaponsManager` linked to staking, so if an admin starts/reactivates an event (or the stale event is set active) the same bug applies wherever `SkillStakingRewardsUpgradeable` is live. BSC/Polygon/OKEx/Aurora staking proxies have the same source implementation; BSC's active upgradeable staking contract is BSC `d6b2...` impl `3caf...` etc. The PoC is on Avalanche because only event #10 is active there.
- No admin/private key is involved; attacker can execute from a fresh EOA. The operator can pause staking (`pause()` onlyOwner EOA) or fix code, but the task is unprivileged extraction at pinned block 104285935 and there is no on-chain timelock blocking immediate repeat.
- `SpecialWeaponsManager.claimShardRewards` accepts any eventId for shard accounting but `orderSpecialWeaponWithShards` enforces `isEventActive`, so only active event #10 can be converted to an NFT today.
- Related non-extractable observations (not promoted): `PvpRankings.handlePrepareDuel` overwrites `_ownerByCharacter[defenderID]` with attacker, but reward payout only occurs in restricted `restartRankedSeason` and no user-callable claim for that character exists (conditional on admin action); `SkillStakingRewardsUpgradeable.recoverERC20` lacks staking-token guard but is onlyOwner; `Treasury` active Avalanche project #19 holds 117.158 SKILL but `claim()` requires game `tokenRewards` balance and deducts the user's own rewards; no unprivileged path found.

## 7. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_41/work/cryptoblades/fuzz
export AVALANCHE_RPC=https://avalanche-c-chain-rpc.publicnode.com
forge test --match-test test_exploit_phantom_staking -vvv
cat poc_summary.txt
```

Observed CI run `52271116225` (`poc-phantom-r7`) at fork block 104285935: `[PASS] test_exploit_phantom_staking() (gas: 10951089)`; summary in `../evidence/poc_summary.txt`. The test uses `vm.createSelectFork` at the latest Avalanche block, records `fork_block`, then rolls back 50 existing blocks so SafeRandoms' `blockhash(block.number-1)` resolves to real historical hashes (synthetic future blockhash is zero); it funds the attacker from the SKILL token contract holder using `vm.prank(SKILL)` on the fork (no mainnet transactions/broadcasts). All calls to Game/SWM/staking/Weapons are made with `vm.prank(attacker, attacker)` as an unprivileged EOA.

### PoC summary output

```text
fork_block=104285935
fork_timestamp=1798451937
skill=0x483416eB3aFA601B9C6385f63CeC0C82B6aBf1fb
game=0x46419526a59ec1d73b72620ae16da091bE8486bd
staking=0xE8f14F0a5a5f059ae060664e0f165B7e5A52e4e5
swm=0x7825D5dA2Ce0dcA8733e40685a01Bd2eD90FC800
weapons=0xe8f172B51186A4c8127D5eE05617dCA6aAf478fE
attacker=0x000000000000000000000000000000000000bEEF
unit_cost_skill=129964133118384719
cycle_cost_skill=2079426129894155504
stake_amount_wei=8497704519576622016
staked_balance_after_spend_wei=179999999999999940
weapons_from_mints=40
shards_rewards_after_360d_plus_1h_wei=305952769806923295167
honest_shards_from_remaining_stake_wei=6480749999999997839
claimed_shards=300
forged_special_weapon_id=6141
forged_weapon_type=10
forged_weapon_stars=4
shards_after_one_more_day_wei=6802540258880957368
weapon_balance_final=41
```
