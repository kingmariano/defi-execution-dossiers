# Boxa V1 — holder-reward capture via PoolManager borrow during unlocked distribution

- **Slug:** `boxa-v1` (Boxa V1, category Launchpad, track `prediction-launchpad`)
- **Pinned block / chain:** Elysium chainId `99901`, block **28,913,000**
- **Verdict / confidence:** **EXTRACTABLE / HIGH** (deterministic fork PoCs at pinned block; no privileged role, no capital beyond gas)
- **Primary contracts:**
  - Boxa V4 PoolManager (own Uniswap v4 fork): `0x06C63714fBf1F5753017123E2fcfdEDE4540B2c4`
  - BoxaV4Hook (v4 main hook): `0xBCc1f22D137C1D98DFa5548E4d4261D7aEe06acC`
  - BoxaV4PairsHook: `0xB3E25cDF4a2F42e7F37Ab3ae43bFb90eE8052acc`
  - BoxaV4MemePairsHook: `0xD2F8e16ba85e9d160724e893b3ebce53d00e6Acc`
  - BoxaV4Launcher: `0x00d4c904f74F74C6920C95E3EE807AB3C52DD205`
  - WORTH token (example victim pool): `0x3aE7f518342C134064cDe0F3E43F4a43603b2c45`
  - ETHEL token (second example): `0x866BE81dC10971983737c6DEeA0C6d4294AE1CA6`
- **PoC paths:**
  - `waves/wave_10/work/boxa-v1/fuzz/test/WorthAttack.t.sol`
  - `waves/wave_10/work/boxa-v1/fuzz/test/EthelAttack.t.sol`
  - run: `forge test --fork-url https://rpc.elysium.kinetiq.xyz --fork-block-number 28913000 --match-test testWorth -vvvv`
  - output recorded in `waves/wave_10/work/boxa-v1/fuzz/worth_pinned.log` and `waves/wave_10/work/boxa-v1/fuzz/ethel_pinned.log`

## Summary

Boxa V1's launched tokens are dividend-bearing ERC-20s with `earns(address)` excluding the Boxa V4
PoolManager (`0x06C6…`) from the holder-reward earning set. `earningSupply()` is the supply that
earns holder rewards. The hook's permissionless `releaseHolderRewards(bytes32 poolId)` takes the
pending holder fee share for a pool and calls `token.distribute(amount)`, which increments
`magnifiedDividendPerShare += amount * 2^128 / earningSupply()` at the moment of distribution.

While the Uniswap-v4 PoolManager is **unlocked**, anyone can `take()` the launched token reserves
held by the PoolManager for free (settling them back before the unlock ends). Moving the
PoolManager's token balance to the attacker makes the attacker hold nearly the whole supply while
`earningSupply()` becomes nearly the whole total supply. Calling `releaseHolderRewards(poolId)`
during that unlock splits the already-accumulated pending holder rewards over the inflated
attacker balance, crediting the attacker through the token's per-account dividend corrections.
The credit persists after the tokens are returned to the PoolManager. The attacker then calls
`claimRewards(token, attacker)`, which invokes `token.withdraw(attacker)` and pays the credit from
the hook's native-HYPE ERC-6909 claim in the PoolManager.

This is the same V1 holder-reward capture described by SolidProof's Boxa re-audit
(`app.solidproof.io/projects/boxa`, BOXA Hook Audit). SolidProof states the prior-version high
finding was resolved only in **BoxaUniHookV2** (V2 deployed at `0x5125…` on the official Uniswap v4
PoolManager); the Boxa V1 own-PoolManager hooks remain live, immutable, and do not check
`isUnlocked` in `releaseHolderRewards`. The audit also states the code cannot be upgraded, so a
fix requires a new hook generation.

## Relevant source / selectors (verified by on-chain bytecode and calls)

BoxaV4Hook (`0xBCc1…`, code size 9,975; runtime hash `0x210aad55bc3dee165cb7855e5e08c4466e66640d9f73ad25a758d430929954c2`):

| Selector | Function | Notes |
|---|---|---|
| `0x988b1fa7` | `poolOf(address)` | token → bytes32 poolId |
| `0xae632950` | `releaseHolderRewards(bytes32)` | **permissionless**; reads pending holder reward slot, calls `token.distribute(pending)`, emits `HolderRewardsReleased` (`0x007dad2e…`) |
| `0xf1e42ccd` | `claimRewards(address,address)` | calls `token.withdraw(account)`, burns hook ERC-6909 native claim, `take(currency0=native, to, amount)` |
| `0x91dd7346` | `unlockCallback(bytes)` | hook unlock handling (not the attacker's unlock callback) |
| `0xee460e24` | `processBuyback(...)` | treasury-restricted in V1 (`0xda4945…`) |
| `0x618f105b / 0x861fbe84` | `proposeCreator / acceptCreator` | creator handover per pool |

Token runtime (e.g., WORTH `0x3aE7…`, size 3,920; ETHEL `0x866B…`, size 3,920):
`distribute(uint256)` `0x91c05b0b` (only hook), `withdraw(address)` `0x51cff8d9` (only hook),
`earningSupply()` `0xdc95029c`, `earns(address)` `0x18b0333c`, `rewardsOf(address)` `0x479ba7ae`,
`withdrawn(address)` `0x6ef61092`. `earns(PoolManager) == false`, `earns(attacker) == true`.

## PoC and measured state (pinned block 28,913,000)

### WORTH (`0x3aE7…`, poolId `0xe205a3609dd56d4037228b1d55c39c62675cd8daa458ecf5d248f800f1f173fc`)

| Quantity | Before | During unlock (after `take`) | After settle | After claim |
|---|---:|---:|---:|---:|
| PoolManager WORTH balance | 953,404,078,028,114,563,295,991,692 wei | 0 (attacker holds it) | 953,404,078,028,114,563,295,991,692 wei | unchanged |
| `earningSupply()` | 46,595,921,971,885,436,704,006,482 | 999,999,999,999,999,999,999,998,174 | — | — |
| Hook pending holder reward (storage `0x519e21cd(poolId)`) | **20,307,201,564,806,229 wei** | distributed in same unlock | 0 | 0 |
| Attacker `rewardsOf` credit | 0 | — | **19,360,968,785,225,168 wei** | 0 after withdraw |
| Attacker native HYPE gained | — | — | — | **19,360,968,785,225,168 wei (0.019360968785225168 HYPE)** |

- Capture ratio: **19,360,968,785,225,168 / 20,307,201,564,806,229 = 95.34 %** of the pool's pending
  holder rewards. (The PoolManager held 95.34 % of WORTH supply; the borrowed balance therefore
  became 95.34 % of the inflated earning supply.)
- Gas measured at pin: attacker `unlock` call 159,619 gas + `claimRewards` 101,180 gas =
  **260,799 gas**. At Elysium base fee observed `500,050,000 wei` (0.50005 gwei, Opsis `/v1/stats`):
  ~`130,412,976,150,000 wei` = **0.0001304 HYPE**. Net = **0.01923 HYPE (~$1.27 at $66/HYPE)**;
  profitable even at >50 gwei (gas < 0.013 HYPE).
- PoC trace proves `releaseHolderRewards` called `token.distribute(20307201564806229)` while
  `earningSupply` was 1e27−1826, returned the borrowed WORTH to the PoolManager and settled the
  v4 delta, and the credit persisted until `claimRewards` paid native HYPE.

### ETHEL (`0x866b…`, poolId `0x4c17a052705e7e78bf2cfa242dd3f9cbf5002c8ae0070869604f9b544192b2b7`)

- PoolManager ETHEL balance 786,365,300,472,301,283,904,394,314 wei; `earningSupply()` before
  213,634,699,527,698,716,095,603,860; during unlock 999,999,999,999,999,999,999,998,174.
- Hook pending holder reward `212,961,980,400,731 wei`; `releaseHolderRewards` called
  `distribute(212961980400731)`; attacker credit `167,465,911,706,997 wei` (**78.64 %**);
  `claimRewards` paid **0.000167465911706997 HYPE** to attacker. ETHEL's PoolManager held 78.64 %
  of supply, matching the captured fraction.

### Aggregate pending rewards

A partial scan of the Opsis `boxa-v4` index (1,914 tokens x 3 hooks = 5,742 calls; scan stopped at
3,600 attempted, 2,400 RPC-rate-limit errors, 1,200 successful calls) found 69 distinct hook/token
pairs with non-zero pending holder rewards totalling **38,531,042,243,453,266 wei = 0.03853 HYPE
(~$2.54)**; the attack can process all such pools in
one `unlock` (take each token's PoolManager balance) and then claim each pool, amortising the
unlock gas across pools. WORTH alone (0.01936 HYPE) is already net positive after 0.00013 HYPE gas;
the aggregate from a full scan would be larger (this partial scan had a 67% error rate) and the same
mechanism applies to hook pairs (`0xB3E2…`) and meme-pairs (`0xD2F8…`) wherever pending holder
rewards are non-zero.

## Attack path (exact)

1. `PoolManager.unlock(abi.encode(...))` — attacker contract becomes the `IUnlockCallback`.
2. In `unlockCallback`:
   - `uint256 bal = WORTH.balanceOf(POOL_MANAGER);`
   - `POOL_MANAGER.take(WORTH, address(attacker), bal);` → WORTH moves from the excluded
     PoolManager to the attacker; `earningSupply()` jumps from 4.6596e25 to 1e27−1826.
   - `HOOK.releaseHolderRewards(poolId);` → hook sends the pending holder reward
     (20,307,201,564,806,229 wei) to `WORTH.distribute(...)`; token records attacker's per-account
     dividend correction for nearly the whole supply.
   - `POOL_MANAGER.sync(WORTH); WORTH.transfer(POOL_MANAGER, bal); POOL_MANAGER.settle();` → v4
     currency delta returns to zero; tokens are back where they started.
3. After unlock, attacker's `WORTH.rewardsOf(attacker)` is still 19,360,968,785,225,168 wei.
4. `HOOK.claimRewards(WORTH, attacker)` → `WORTH.withdraw(attacker)` returns the credit; hook burns
   its ERC-6909 native claim and `PoolManager.take(native, attacker, credit)` sends native HYPE.
5. Attacker balance delta: **+19,360,968,785,225,168 wei native HYPE**; PoolManager token balance
   unchanged; attacker holds zero WORTH after settlement.

## Classes / invariants violated

- **U-02 value custody / U-07 fee-reward accounting:** holder rewards are owed by the hook's
  native-HYPE claim, but the entitlement split is computed from a live balance (`earningSupply`)
  that an unprivileged attacker can borrow from the PoolManager in the same transaction.
- **U-05 share/NAV conservation / U-09 ordering & unlocked-state read:** the token's dividend
  `distribute` is called while the PoolManager is unlocked; the excluded PoolManager balance is
  temporarily moved to the attacker, who then owns almost all earning supply.
- **PRD-05 upgrade/launchpad accounting (sibling class):** the immutable V1 hook cannot be paused
  or patched; the fix requires new hook/launcher deployment.

## Preconditions / risks

- No role, signature, allowlist, capital or oracle condition: attacker only needs gas; it uses the
  public PoolManager `unlock`/`take` flash accounting and the permissionless hook
  `releaseHolderRewards(bytes32)` / `claimRewards(address,address)`.
- The attacker must know the poolId (`hook.poolOf(token)`) and the hook must have pending holder
  rewards (`storage_map` slot `0x519e21cd(poolId)` non-zero). Pending rewards are accumulated by
  trading fees and persist until released.
- Elysium batch confirmation latency does not affect execution (atomic single transaction).
- If a pool-specific pending reward is zero, skip it; no loss beyond shared unlock gas.
- The same V1 code exists on the Boxa V4 Pairs/MemePairs hooks (`0xB3E2…`, `0xD2F8…`) and on the
  earlier BoxaUni V1-family hooks (fixed only in the separate BoxaUniHookV2 `0x5125…` per
  SolidProof); confirm pending reward before targeting a hook.
- Mitigation: add an `isUnlocked` guard in `releaseHolderRewards` and exclude/ snapshot earning
  supply outside unlock (as V2 did); pause or migrate V1 liquidity; no in-place fix is possible
  because the hook is immutable.

## Falsifier

The verdict would be overturned by any of: `releaseHolderRewards` reverting while the PoolManager
is unlocked at `0x06C6…` (as V2 does); `WORTH.distribute` not increasing the attacker's
`rewardsOf` while the attacker temporarily holds the PoolManager's WORTH balance; or
`claimRewards` not paying the credited native HYPE. None holds at block 28,913,000 (PoC succeeds).
