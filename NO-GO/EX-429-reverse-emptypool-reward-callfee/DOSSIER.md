# Reverse Protocol — uncapped CoffinMakerV2 reward accrual lets any EOA harvest 365,849 T2 call-fee and drain the protocol-owned T2/WONE and T2/UST pools

**Campaign:** remaining-defi-categories / wave 68 / agent 02
**Target:** Reverse (`reverse`, Reserve Currency, stablecoins track)
**Chain:** Harmony One (chain id 1666600000)
**Pinned block:** 93,624,315 (timestamp 1789051303)
**Verdict:** EXTRACTABLE (confidence HIGH)
**Dossier path:** `extractables/reverse-emptypool-reward-callfee.md` (no EX number assigned)

## Addresses

| Role | Address | Notes |
|---|---|---|
| ReverseVault (vulnerable caller of masterchef) | `0x9a50FBc4914D920Dc54aF3B4AD4Ee38F7F72b9Ae` | `token()` = T2 `0x5a24…`, `masterchef()` = `0xa385…`, `totalShares` = 2312e18, `treasury` = Reverseum `0xb690…` |
| CoffinMakerV2 (MasterChef, second deployment) | `0xa385399b4De3B5F01A31b0e753F32E18e526dB8f` | `rewardToken` = T2, `fund` = Reverseum `0xb690…`, `dev_fund`/`marketing_fund` = `0x2b1f…`; `rewardPerSecond` = 1.5e18, `totalAllocPoint` = 100; `endTime` = 0 and never used in `updatePool` |
| TESTRVRS token (T2) | `0x5A24e33c1F3Ac55B96F818D40d0Ad97F71b42658` | 18 decimals, supply 10,001,400,606.349999583102959616; owner = CoffinMakerV2 |
| Reverseum treasury/fund (pool LP owner) | `0xB6901a6A14417B0DaA37380770BF0C9bd16EfD5D` | gate = CoffinMakerV2; holds 100,356,656,314,599,949,128 of 101,341,687,345,063,671,318 LP = 99.03% of the T2/WONE pool |
| T2/WONE pair | `0x006d392B015D154F6580f68d659f803F0D22BcEE` | DefiKingdoms pair, token0 T2, token1 WONE; reserves 105.011713960651436257 T2 / 98.064115410053324169 WONE at block 93,624,315 |
| T2/UST pair | `0x513568F49e384811d7cf7E6de4DAa4dDC3c4a779` | DefiKingdoms pair, token0 UST, token1 T2; reserves 1.384891535296890658 UST / 1.523674171492158375 T2 |
| WONE | `0xcF664087a5bB0237a0BAd6742852ec6c8d69A27a` | wrapped native ONE |
| UST | `0x224e64ec1BDce3870a6a6c777eDd450454068FEC` | wrapped UST |
| Attacker | `0x000000000000000000000000000000000000bEEF` | unprivileged EOA (no roles, no allocations) |

## Bug

`CoffinMakerV2` (a MasterChef fork) has two coupled defects:

1. **Uncapped/unbounded reward accrual (`CoffinMakerV2.updatePool`)**: `endTime` is declared but never set or checked. `updatePool(pool 0)` computes
   `reward = (block.timestamp - pool.lastRewardTime) * rewardPerSecond * allocPoint / totalAllocPoint`
   with pool 0 `allocPoint = 40`, `totalAllocPoint = 100`, `rewardPerSecond = 1.5e18`, and `lastRewardTime = 1,636,839,426` (2021-11-05). At block 93,624,315 (timestamp 1,789,051,303), ~152.2 million seconds of emissions (91,327,126.2 T2 total reward computed in the trace below) are minted in a single `updatePool(0)` call: the trace shows 10,959,255.144 T2 minted to `dev_fund`, 7,306,170.096 T2 to `marketing_fund` (both 0x2b1f…) and 73,061,700.96 T2 to the `fund` (Reverseum 0xb690…), leaving the call-fee source at the vault. There is no end-time cap, emission budget check, or per-epoch cap.
2. **Permissionless fee extraction in `ReverseVault.earn()`**: `ReverseVault.earn()` is `external notContract whenNotPaused`; any EOA can call it. It calls `IMasterchef(masterchef).harvest(0, address(this))`, then charges `performanceFee = 200` (2%) to `treasury` and `callFee = 50` (0.5%) to **`msg.sender`** on the entire harvested `available()` T2 balance, then restakes the remainder. The pending harvest belongs to the vault's existing shares, but the caller captures 0.5% of the entire four-year emission backlog for zero stake.

The same `updatePool` also contains an empty-pool state bug: when `lpSupply == 0`, it writes the memory copy back to storage, then sets `pool.lastRewardTime = block.timestamp` on the local copy and returns, so storage `lastRewardTime` is never advanced. Pool 1 (`lpToken = 0x006d39…`, `allocPoint = 50`) currently has zero staked LP and a stale `lastRewardTime`; a first depositor can capture ~102M T2 in the same way (alternate same-root-cause path, not needed for the PoC because the dump is already bounded by the pool's WONE/UST reserves).

## Exploit path (PoC executed on Harmony fork at block 93,624,315)

The PoC is `research/campaigns/remaining-defi-categories/waves/wave_68/work/reverse/fuzz/test/ReversePoC.t.sol` (`test_Exploit_VaultEarn_CallFee_ThenDumpT2`).

1. Attacker EOA calls `ReverseVault(0x9a50).earn()` with `tx.origin == msg.sender == attacker` (passes `notContract`).
   - `CoffinMakerV2.harvest(0, vault)` runs `updatePool(0)`, mints 10,959,255.144 T2 to `dev_fund`, 7,306,170.096 T2 to `marketing_fund` (both 0x2b1f…) and 73,061,700.96 T2 to `Reverseum` (`fund`), and credits the vault 73,169,939.597 T2 pending (trace).
   - `ReverseVault.earn()` transfers 2% (`1,463,398.791941348534165836` T2) to `treasury` (Reverseum), transfers 0.5% **`365,849.697985337133541459` T2** to the attacker, and restakes the remaining ~71.34M T2 into masterchef pool 0.
2. Attacker transfers `364,849,697,985,337,133,541,459` T2 (the call-fee gain minus the 1000e18 reserved for the second pair) to pair `0x006d…` and calls `swap(0, 98,035,813,655,829,633,956, attacker, "")` (one wei below the 0.3%-fee formula output):
   - Computed exact `amountOut = 98,035,813,655,829,633,955` wei WONE (after 1-wei safety); the pair sends **98.035813655829633956 WONE** to attacker.
3. Attacker transfers `1000e18` T2 to pair `0x5135…` and swaps for **1.382778291998577443 UST**.
4. Attacker can sell WONE to `1USDC` via the DefiKingdoms WONE/1USDC pair `0xbf255d8c30dbab84ea42110ea7dc870f01c0013a` (reserves 462,498.866032 1USDC / 2,574,788.635763 WONE at pinned state; WONE ≈ $0.1796) for ≈ **$17.61**, plus UST≈$0.24 at the UST/WONE pair (`0x4dab…`, 0.9742 WONE/UST), total ≈ **$17.85**.

### Before / after state deltas (pinned block 93,624,315)

| Account / item | Before | After | Delta |
|---|---:|---:|---:|
| Attacker T2 | 0 | 365,849.697985337133541459 | +365,849.697985337133541459 T2 |
| Attacker WONE | 0 | 98.035813655829633956 | +98.035813655829633956 WONE |
| Attacker UST | 0 | 1.382778291998577443 | +1.382778291998577443 UST |
| T2/WONE pair `0x006d` WONE reserve | 98.064115410053324169 | ≈0.028301754223690213 | −98.035813655829633956 WONE |
| T2/UST pair `0x5135` UST reserve | 1.384891535296890658 | ≈0.002113243298313215 | −1.382778291998577443 UST |
| ReverseVault totalShares | 2,312,000,000,000,000,000,000 | unchanged | 0 |
| Gas used (single test run) | — | 645,790 gas | gas price 100 gwei (Harmony RPC `eth_gasPrice`) = 0.064579 ONE ≈ $0.0116 |

Net attacker value: **+98.0358 WONE + 1.3828 UST − 0.0646 ONE gas ≈ $17.84** (using on-chain DefiKingdoms quotes). The loss is borne by liquidity providers of `0x006d`, of which Reverseum (`0xB690…`, owned by Reverse protocol/deployer) holds 99.03% of LP tokens; the attacker therefore drains protocol-owned liquidity. No privileged key, role, approval, or flash loan is required; only an EOA with gas and two post-harvest swaps.

The exploit is exact and deterministic at the pinned block. On-chain code hashes for the vault, masterchef, T2, Reverseum and pairs were verified on Harmony RPC (`api.harmony.one` and `harmony-0.drpc.org`, zero mismatches; see `work/reverse/evidence/codehash_clusters.json`). The `earn()` call itself requires `msg.sender == tx.origin` and no code (`notContract`), so the attacker is an EOA (the PoC uses `vm.prank(attacker, attacker)`); the two swaps can be sent by the same EOA in subsequent transactions.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_68/work/reverse/fuzz
forge test --match-test test_Exploit -vv
```

The test uses `vm.createSelectFork("https://api.harmony.one", 93_624_315)` and asserts `woneGain > 90e18` and `ustGain > 1e18`. Observed local run (1.17 s, 645,790 gas; log at `work/reverse/evidence/poc.log`):

```
[PASS] test_Exploit_VaultEarn_CallFee_ThenDumpT2() (gas: 645790)
Logs:
  vault_balance_before: 2312000000000000000000
  t2_callfee_gain: 365849697985337133541459
  wone_gain: 98035813655829633956
  ust_gain: 1382778291998577443
```

## Fix

- In `CoffinMakerV2.updatePool`, enforce an `endTime`: `if (endTime == 0) endTime = ...` / require `block.timestamp <= endTime` and cap `delta` to `min(block.timestamp, endTime) - lastRewardTime`; advance `lastRewardTime` in storage on the `lpSupply == 0` branch (`poolInfo[_pid] = pool; poolInfo[_pid].lastRewardTime = block.timestamp;`).
- In `ReverseVault.earn`, charge `callFee` only on *newly harvested* rewards and cap it, or require a keeper role / exclude existing principal and accumulated-but-unharvested emissions from the 0.5% calculation; do not pay a percentage of a multi-year backlog to an arbitrary caller.

## Risks / limits

- The exploit requires live T2/WONE and T2/UST pool liquidity (present at block 93,624,315); actual WONE out is bounded by the pair reserves.
- Gas price/ONE price vary; at observed 100 gwei and any reasonable ONE price, the 98.03 WONE gain dominates 0.0646 ONE gas by >1,000x. Even at a conservative $0.001/ONE the gain is ~$0.098 vs ~$0.000065 gas.
- No privileged role is used; the attacker starts with zero protocol tokens and only pays gas.
- The alternate first-depositor empty-pool path (masterchef pool 1, `allocPoint=50`, `lpSupply=0`) yields ~102M T2; it shares the same root cause (stale `lastRewardTime` on zero supply / no endTime).

## Skills used

- `nemesis-auditor`: Feynman pass on `CoffinMakerV2.updatePool` / `ReverseVault.earn` exposed the uncapped reward backlog and caller-paid callFee; state pass mapped `lastRewardTime`/`accRewardPerShare`/`user.rewardDebt` desync (including the empty-pool memory-write bug).
- `state-inconsistency-auditor`: coupled state map (`lastRewardTime ↔ accRewardPerShare ↔ user.rewardDebt ↔ rewardPerSecond ↔ endTime`) found missing `endTime` update and stale `lastRewardTime` when `lpSupply==0`.
- `feynman-auditor`: questioned why `earn()` charges `callFee` on `available()` rather than delta, and why `endTime` exists unused; verified with fork PoC.
