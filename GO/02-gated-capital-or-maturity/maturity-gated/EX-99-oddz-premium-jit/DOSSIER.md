# Oddz — JIT liquidity captures expired-option premium credited to unlock day

**Slug:** `oddz`
**Chain:** Avalanche C-Chain (chain ID 43114), pinned block `103893133`
**Primary track:** `basis-options` / `liquidity-pool-premium-accounting`
**Verdict:** `EXTRACTABLE` / `HIGH`
**Finding class:** stale-day premium attribution + same-day JIT LP share capture (BAS-06 LP/premium accounting, U-07 fee/reward accounting; analogous to JIT liquidity harvesting)

## Protocol context

Oddz is an on-chain options protocol. Option buyers pay a premium in USDC.e
(`0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664`, 6 decimals) into the
`OddzLiquidityPoolManager` (`0x6a165bA195D9d331b2A1C9648328d409aA599465`), which
mints `oUSD` LP shares to liquidity providers. Option creation locks liquidity
from one or more `OddzLiquidityPool` contracts, and on expiry the option is settled
by the permissionless `OddzOptionManager.unlock(optionId, referenceId)`.

At the pinned block the protocol is dormant but still holds live value:

- `OddzLiquidityPoolManager` USDC.e balance: `721,984,701` micro-USDC (`721.984701 USDC.e`).
- `OddzOptionManager` (`0xcc57e143deE113B2d22f4b520BDFd2710E2B5C7E`) has `1,128` options in
  `OddzOptionManagerStorage` (`0xf33ab37AEE56250756795e96Ea1BAACD693f824c`):
  `571` Expired, `554` Exercised, and **3 Active** options that expired long
  ago and were never unlocked: IDs `1125`, `1126`, `1127`.
- The 3 Active options have locked premiums totalling `40,928,672` micro-USDC:
  - option `1125`: premium `9,607,206`, lockedAmount `395,757,569`, expiration `1723744751`
  - option `1126`: premium `9,091,710`, lockedAmount `54,939,765`, expiration `1723622406`
  - option `1127`: premium `22,229,756`, lockedAmount `584,731,040`, expiration `1739570377`
- All 3 options settle out-of-the-money (profit = 0), so unlocking them credits the premium to the
  liquidity pools rather than paying option holders.
- `premiumLockupDuration` in the LP manager is `14 days` (constant/setter in verified
  `OddzLiquidityPoolManager` source, `contracts/Pool/OddzLiquidityPoolManager.sol` line 53).

## Core addresses

| Role | Address |
|---|---|
| OddzLiquidityPoolManager (oUSD) | `0x6a165bA195D9d331b2A1C9648328d409aA599465` |
| OddzOptionManager | `0xcc57e143deE113B2d22f4b520BDFd2710E2B5C7E` |
| OddzOptionManagerStorage | `0xf33ab37AEE56250756795e96Ea1BAACD693f824c` |
| USDC.e (Avalanche) | `0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664` |
| Pool 1 — AVAX call USD / Black-Scholes / unlimited | `0x968C496267214368ca654315473e207269094d2d` |
| Pool 2 — ALL default pool | `0x173CA11Fe27CA84F30A16528Ecd17781d3AaB987` |
| Pool 3 | `0x24e2f34C2266A7A383175C27CF1452d83Ba7aBb9` |
| Pool 4 | `0xb6Ff69c7446C3e5C85A54DCA2cD76ba559C70318` |
| OddzFeeManager | `0x5917c672afc3ba870e1bdb5cb274418b15441476` |
| OddzAssetManager | `0xb9C5eDe617c6d2b2B478C49B65538E844cB506Fb` |
| OddzPriceOracleManager | `0xaEDD40d78b019381dB2d989fB2fd5EaD3B0BDa61` |
| OddzIVOracleManager | `0x0854dd735572a57ef1307b88bea8c0e305b3c0fa` |
| OddzAdministrator | `0xa3bfa57d2602381d6da6391be57b4a432f5b5f53` |

Deployer lineage: `0xe36b46aea38d1e9c7a4ceb698682bf46932782fe` (CREATE nonce 384 on Avalanche,
see `addresses/oddz.json`). Core contracts are verified sources; liquidity pools are
unverified but the PoC executes directly against their deployed bytecode on a pinned fork.

## Bug

1. `OddzOptionManager.unlock` is permissionless and settles any expired `Active` option:
   on OTM expiry it sets the option state to Expired and calls
   `IOddzLiquidityPoolManager(pool).unlockLiquidity(optionId)`.
2. `OddzLiquidityPoolManager.unlockLiquidity(_id)` loops over the pools that backed the option
   and calls `IOddzLiquidityPool(pool).unlockPremium(_id, premium * share / amount)`.
3. The pool credits the newly released premium to the **current day's** premium bucket
   (`premiumDayPool[day].collected`), not to the day/period when the option was purchased or
   when the LP capital actually bore the option risk. On the pinned fork, unlocking options
   1125/1126/1127 credited `15,918,480` micro-USDC to Pool 1 for the current day alone.
4. LP premium eligibility (`collectPremium(provider, premiumLockupDuration)`) is computed from
   per-day active liquidity snapshots. `addLiquidity` is permissionless and immediately active;
   there is no minimum deposit duration beyond the 14-day premium lockup before withdrawal.
5. Therefore an attacker can:
   - deposit USDC.e into the pool on the same day (`addLiquidity`), immediately before
     calling `unlock`;
   - call `unlock` permissionlessly on the expired Active options, causing premium to be booked
     to today's bucket;
   - wait 15 days (past the 14-day `premiumLockupDuration`), call `getDaysActiveLiquidity` to
     materialize the day's active liquidity snapshot, and call `removeLiquidity`;
   - receive principal plus a share of the released premium proportional to the attacker's
     day-0 active liquidity.

The attacker's deposit is counted as day-0 active liquidity even though the option premium was
paid and the option risk was carried by pre-existing LPs. The expired options can sit Active for
years because nobody is required to unlock them, creating a standing JIT opportunity for any
keeper/attacker who notices the stale option queue.

## Attack path

1. Attacker calls `OddzLiquidityPoolManager.addLiquidity(attacker, Pool1, 100e6)` with
   `100 USDC.e`, receiving `100e6` oUSD. `validCaller(_provider)` only requires
   `msg.sender == _provider`; it is permissionless.
2. Attacker calls `OddzOptionManager.unlock(1125, (1<<64)+806883)`,
   `unlock(1126, (1<<64)+805742)` and `unlock(1127, (2<<64)+202572)`. All three
   historical price lookups return OTM prices, so no option holder profit is paid; status moves
   to Expired and the pool premium is released.
3. Pool 1 records `premiumDayPool[today].collected = 15,918,480` micro-USDC (and Pool 3 records
   `3,030,570`; all four pools together receive `40,928,670` of the `40,928,672` premium, with
   2 micro-USDC floor rounding).
4. Attacker waits 15 days (`block.timestamp + 15 days` in the PoC), calls
   `Pool1.getDaysActiveLiquidity(dayClaim)`, then calls
   `OddzLiquidityPoolManager.removeLiquidity(attacker, Pool1, 100e6)`.
5. LP manager calls `Pool1.collectPremium(attacker, 14 days)` and
   `Pool1.removeLiquidity(100e6, attacker, 14 days)`, transfers principal + eligible premium to
   the attacker, and burns the attacker's oUSD.

## Before / after state (pinned fork, block 103893133)

| Quantity | Before | After | Delta |
|---|---:|---:|---:|
| Attacker USDC.e | `1,000,000,000` micro (seeded with `vm.store` for the test) | `1,013,222,571` micro | **+`13,222,571` micro (+13.222571 USDC.e)** |
| LP manager USDC.e | `721,984,701` micro | `708,762,130` micro | **-`13,222,571` micro** |
| Pool 1 `premiumDayPool[today].collected` | `0` | `15,918,480` micro | +`15,918,480` micro |
| Pool 3 `premiumDayPool[today].collected` | `0` | `3,030,570` micro | +`3,030,570` micro |
| Pool 1 active liquidity (latest day snapshot) | `20,388,688` micro (existing day-0 liquidity) | `120,388,688` micro after attacker deposit | attacker share ≈ 100e6 / 120.388688e6 = 83.06% |

`attacker profit == LP manager loss == 13,222,571` micro-USDC exactly. The attacker's day-0
active-liquidity share (100 USDC vs 20.388688 USDC existing) explains the captured amount
(83.06% of 15.91848 USDC ≈ 13.222571 USDC). Existing `oUSD` holders' shares are now backed by
`13.222571 USDC` less, i.e. the premium meant for LPs who carried the expired option risk was
transferred to the JIT depositor.

## Economics

- Capital: `100 USDC.e` deposited into Pool 1; held for 15 days due to the 14-day
  `premiumLockupDuration`. No flash loan is possible because the position must remain open
  across the lockup.
- Gross profit: `13.222571 USDC.e` in 15 days (13.22% on capital) on the single Pool 1 leg.
- Gas on Avalanche: negligible relative to profit (a few cents at typical C-Chain gas prices).
- Backing: LP manager holds `721.984701 USDC.e` in total; the loss is `13.222571 USDC.e`
  (1.83% of its USDC.e), paid from pre-existing LP assets. All 3 expired Active options are
  consumed in one unlock sequence; the maximum premium sitting in the unlockable queue is
  `40.928672 USDC.e` across all four pools (Pool 1 alone `15.91848 USDC.e`).
- Why now: the IV oracle is out of sync (`lastUpdatedAt = 1782865896`, `delayInSeconds = 604800`),
  so new option purchases revert with `Oddz IV: out of sync`; the protocol has no fresh premium
  inflow. The extractable value is the residual premium locked in the 3 stale Active options
  (40.93 USDC total), not a repeatable flow. Even so it is a real, unprivileged, net-positive
  extraction from existing LPs; the proof above is deterministic at the pinned block.

## PoC

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_19/work/oddz/fuzz/test/JitPremium.t.sol`
- Foundry config: `.../work/oddz/fuzz/foundry.toml` (solc `/tmp/solc083`)
- Test: `testJitPremiumExtraction()`
- Result: PASS — `attacker net profit: 13222571`, `lp loss: 13222571`

Reproduction:

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_19/work/oddz/fuzz
forge test \
  --fork-url https://avalanche-c-chain-rpc.publicnode.com \
  --fork-block-number 103893133 \
  --match-test testJitPremiumExtraction -vv
```

The PoC seeds the attacker's USDC.e balance with `vm.store` (model change to supply the
attacker's own working capital; it does not alter any protocol accounting or LP state) and then
uses only unprivileged external calls (`approve`, `addLiquidity`, `unlock`, time warp,
`getDaysActiveLiquidity`, `removeLiquidity`). The fork executes the deployed Oddz bytecode at
block `103893133`.

## Limits / risks

- **One-shot inventory:** only 3 expired Active options remain; after unlocking there is no new
  premium while IV oracle stays stale. Total extractable premium across all pools is
  `40.928672 USDC.e` before existing LPs' share. This is a small-value extraction, not a
  protocol-wide drain.
- **Lockup/timing:** attacker capital is locked for 14 days after deposit (`premiumLockupDuration`);
  profit is realized only after the lockup and the `getDaysActiveLiquidity` backfill. If another
  LP deposits before unlock, the attacker's share of day-0 premium is diluted proportionally.
- **Pool selection:** Pool 1 carried `15.91848 USDC` of the unlockable premium and had only
  `20.388688 USDC` existing active liquidity, making it the highest-share target. Pool 2 receives
  the largest premium (`18.949050 USDC`) but has other active liquidity; Pools 3/4 receive
  `3.030570 USDC` each. The PoC demonstrates the Pool 1 leg.
- **No admin/governance path used:** `addLiquidity`, `unlock`, and `removeLiquidity` are all
  permissionless; attacker is an ordinary EOA (`0x...bEEF`). No role, private key, or privileged
  call is required.
- **Not a false positive from test setup:** the only `vm.store` is seeding the attacker's own
  USDC.e balance. No protocol storage is modified, no admin role is pranked, and the LP manager's
  USDC.e balance is read directly from the deployed token at the pinned block before and after.

## Cross-references

- Address set / lineage: `research/campaigns/remaining-defi-categories/addresses/oddz.json`
  (505 deployments on Avalanche + Binance; deployers `0xe36b...` and `0xcd89...`, code-hash
  clusters, factory LP pairs, external discovered artifacts).
- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_19/results/oddz.json`
  (`EXTRACTABLE` / `HIGH`, queue rank 914, wave 19 agent 7).
- Verified source evidence: `.../waves/wave_19/work/oddz/raw/src/OddzLiquidityPoolManager_0x6a165b/`,
  `.../raw/src/OddzOptionManager_0xcc57e1/`, `.../raw/options_state.json`,
  `.../raw/locked_entries.json`, `.../raw/balance_scan.json`.
