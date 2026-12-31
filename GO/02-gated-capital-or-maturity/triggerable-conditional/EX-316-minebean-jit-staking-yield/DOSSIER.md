# MineBean — zero-lock Staking allows same-transaction JIT capture of Treasury buyback staker yield (`minebean-jit-staking-yield`)

- **Protocol:** MineBean (Base, DefiLlama category `Gamified Mining`, track `nft-gaming`)
- **Target:** `minebean` (queue rank 2073, wave 42 agent 13)
- **Verdict / confidence:** `EXTRACTABLE` / `HIGH`
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **Chain:** Base mainnet (chain id 8453) only
- **Core addresses (verified source, full lineage in `addresses/minebean.json`):**
  - BEAN token: `0x5c72992b83E74c4D5200A8E8920fB946214a5A5D`
  - Staking: `0xfe177128Df8d336cAf99F787b72183D1E68Ff9c2`
  - GridMining: `0x9632495bDb93FD6B0740Ab69cc6c71C9c01da4f0`
  - Treasury: `0x38F6E74148D6904286131e190d879A699fE3Aeb3`
  - AutoMiner: `0x31358496900D600B2f523d6EdC4933E78F72De89`
  - 5 EIP-1167 clone factories + 13 initialized StrategyVault clones (dust residual balances, no pending ETH rewards; mapped in address JSON)
- **Source equivalence:** all core contracts verified on Etherscan V2 / Blockscout; on-chain code sizes/state read on Base RPC at pinned blocks; verified source matches deployed selectors/behavior in fork tests (e.g., Staking `totalStaked`/`accYieldPerShare`/`withdraw`/`claimYield`, Treasury `executeBuyback` swaps on the live Uniswap v4 pool).

## Root cause

1. **`Staking.deposit()` / `withdraw()` have no time lock, cooldown or minimum holding period and no per-block snapshot** (`contracts/Staking.sol` L102-L176). A depositor receives shares of future yield immediately and can withdraw the full principal in the same transaction.
2. `Staking._updateRewards(user)` records `userRewardsDebt[user] = accYieldPerShare` at deposit, so normal rewards are paid only on the **balance at the instant `distributeYield()` is executed**.
3. **`Treasury.executeBuyback()` is permissionless** and when `vaultedETH >= buybackThreshold` spends the entire vaulted ETH on BEAN via the Uniswap v4 pool, burning 90% and transferring 10% (`toStakers`) to `Staking`, then calling `Staking.distributeYield(toStakers)` (`contracts/Treasury.sol` L113-L166). `Staking._distributeYield` immediately increases `accYieldPerShare += amount * 1e18 / totalStaked` using the **current `totalStaked`**.
4. Therefore an attacker can, in one transaction and with no holding period:
   - deposit a large BEAN amount into `Staking` immediately before the buyback,
   - call `Treasury.executeBuyback()` themselves (permissionless),
   - call `Staking.claimYield()` to claim `largeShare * toStakers`,
   - call `Staking.withdraw(principal)` to recover the full BEAN principal,
   - all atomically; existing stakers are diluted and the attacker captures a pro-rata slice of protocol buyback revenue without bearing staking risk or time lock.

## Live state and timing gate

Pinned PoC block: Base block **74649687** (`0x472b998`-class block; hash from `work/minebean/evidence/pinned_state.json`), timestamp `1798120313`, immediately before the real successful `executeBuyback` tx `0x91ae7549...` at block 74649688.

| Quantity | Value at block 74649687 |
|---|---:|
| `Treasury.vaultedETH()` | `100,033,271,253,292,482` wei = **0.100033271253292482 ETH** |
| `Treasury.buybackThreshold()` | `100,000,000,000,000,000` wei = **0.1 ETH** |
| `Treasury.canExecuteBuyback()` | `(true, "")` |
| `Treasury.totalBuybacks()` | 5,199 (live permissionless buyback history) |
| `Staking.totalStaked()` | `36,431,513,344,545,558,399,312` wei = **36,431.513344545558399312 BEAN** |
| `Staking.accYieldPerShare()` | `2,291,259,137,831,899,646` |
| `Staking.totalYieldDistributed()` | `30,695,218,785,514,183,530,499` wei = **30,695.218785514183530499 BEAN** |
| `Staking` BEAN balance | `38,164.318887020029106099 BEAN` |
| `Bean.totalSupply()` / `totalMinted()` | `185,221.052105519416868845` / `486,333.6 BEAN` (owner renounced, minterFrozen=true, minter=GridMining) |

At the current audit snapshot (block **76310000**, timestamp `1798452375`) the *same live contracts* are at `vaultedETH = 54,902,634,353,547,685` wei (0.054902634353547685 ETH), threshold 0.1 ETH; `totalStaked = 37,548.247966407267544527 BEAN`. The active GridMining game (current round 388k+, 60-second rounds) continuously streams 10% of losers-after-admin into Treasury, so the threshold-crossing event is live and recurring. **Trigger:** as soon as `vaultedETH >= 0.1 ETH` (observed 4 times historically in the days before the snapshot; 5,202 buybacks total), any BEAN holder can atomically execute the JIT path; alternatively front-run the operator/keeper's own `executeBuyback()` call in the same block. The current snapshot is below threshold, so this is a **capital + timing gate**, not a missing exploit step.

## Bug and trigger path (one transaction, deployed code)

`JitAttacker.attack(amount)` in `work/minebean/fuzz/test/MineBeanJitPoC.t.sol`:

```solidity
bean.approve(address(staking), type(uint256).max);
staking.deposit(amount);          // no lock/cooldown; debt set at current accYieldPerShare
treasury.executeBuyback();        // permissionless when vaultedETH >= threshold
staking.claimYield();             // captures amount/(oldStaked+amount) of 10% staker yield
staking.withdraw(amount);         // returns full BEAN principal immediately
```

`executeBuyback` reverts only below threshold or when spot is worse than TWAP by more than `slippageBps` (currently 100 ticks = 1%); at block 74649687 `canExecuteBuyback()` was true. No admin/governance role or signature is used. The attacker does not need to hold BEAN across blocks: principal is returned in the same transaction; an existing BEAN holder can perform this atomically with zero price risk (no swap needed). A flash-borrow inside the same tx would need to avoid nesting the v4 `PoolManager.unlock` lock, so the documented capital gate is a BEAN balance at transaction start (existing holder / OTC loan).

## PoC result (deployed-code fork, CI)

- **Harness:** `work/minebean/fuzz/test/MineBeanJitPoC.t.sol` (Foundry fork at block 74649687; calls deployed Staking/Treasury/Bean code directly; `JitAttacker.attack()` executes all steps in one transaction).
- **CI run:** `52273992166` (`pocfuzz`), conclusion **success**, `machine: github-actions`; log `work/minebean/evidence/ci_minebean_pocfuzz.log`; artifacts `work/minebean/ci-artifacts/run-52273992166/`.
- **Tests:** `test_jit_attacker_captures_buyback_staker_yield` PASS; `testFuzz_jit_profit_positive(uint256)` PASS with **1,000 fuzz runs** (bound 1,000–100,000 BEAN stake, every run yields positive attacker profit).

Observed values (from CI log):

| Field | Value |
|---|---:|
| `vaultedETH_spent` | 100,033,271,253,292,482 wei (0.100033271253292482 ETH) |
| `totalStaked_before` | 36,431.513344545558399312 BEAN |
| `attacker_principal` | 50,000 BEAN |
| `staker_yield_distributed_BEAN` | **124.468678678456583742 BEAN** (10% of buyback) |
| `attacker_profit_BEAN` | **72.00422268570135 BEAN** (57.85% of total staker yield) |
| `attacker_balance_before` | 100,000 BEAN (funded attacker contract) |
| `attacker_balance_after` | 100,072.00422268570135 BEAN |
| gas | 492,982 gas (single tx; Base gas cost negligible) |

Before/after coupled state: `Staking.totalStaked` returns from 86,431.513... (after deposit) to **36,431.513344545558399312 BEAN** after withdrawal; `accYieldPerShare` increases by the full 124.468678678456583742 BEAN distribution; attacker keeps the 72.004... BEAN yield. Existing stakers receive only the remaining 52.464... BEAN of their own distribution. In USD terms at the 2026-12-28 DefiLlama BEAN price `$0.0854775666`, attacker profit is **≈ $6.15** per threshold event (total staker distribution ≈ $10.64), with gas < $0.01 and no lockup or slippage. Historical buybacks occurred repeatedly (5,202 total; latest successful at block 74649688, 2026-12-24), and the game is currently live, so this repeats whenever the threshold is reached unless fixed. Profit scales with attacker principal: capture fraction = `X / (36,431.5 + X)`.

## Risks / limitations

- The attack is atomic and unprivileged; it requires no victim action, signature, admin key, or approval beyond the attacker's own BEAN.
- Gate is capital + timing: `vaultedETH >= 0.1 ETH` and the `executeBuyback` TWAP check must pass; at the exact current snapshot vaultedETH is 0.0549 ETH, so the attacker waits for (or front-runs) the next threshold event; the attacker cannot self-fund the threshold profitably (cost of generating vaultedETH > captured 10%).
- If the attacker is an existing BEAN holder, principal has no price risk and is returned in the same transaction. A flash lender would need BEAN without nesting v4 PoolManager.unlock with `Treasury.executeBuyback` (not required for the finding).
- Honest stakers' share of buyback yield is diluted; principal is not at risk, so this is a yield-capture/accounting finding (HIGH) rather than a vault-drain.

## Suggested fixes

1. Require a minimum staking age / lockup (e.g., >= 1 block or 24h cooldown) before staked balance earns yield, or snapshot eligible stake before distributions.
2. Weight `distributeYield` by time-integrated stake (`rewardPerToken` streaming over a duration rather than instant `accYieldPerShare += amount/totalStaked`), or reward only balances held at the previous block/epoch snapshot.
3. In `Staking`, have `deposit`/`withdraw` checkpoint and exclude same-block deposits from the next `distributeYield` event, and/or make `Treasury.executeBuyback` a keeper/private-triggered action with a pre-snapshot (so it cannot be sandwiched by a JIT deposit).

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_42/work/minebean/fuzz
BASE_RPC="https://mainnet.base.org" forge test \
  --match-test "test_jit_attacker_captures_buyback_staker_yield|testFuzz_jit_profit_positive" \
  --fuzz-runs 1000 -vv
```

CI invocation (reproducible on GitHub Actions via `ci/ci_heavy.sh`): run `52273992166`, job `pocfuzz`, slug `minebean`, wave 42; artifact log
`work/minebean/ci-artifacts/run-52273992166/audit-ci-w42-minebean-pocfuzz/ci-run-pocfuzz.log`.

## Falsifier

A call to `Treasury.executeBuyback()` at block 74649687 (or any block where `vaultedETH >= buybackThreshold`) that reverts, or a same-transaction `Staking.deposit` → `executeBuyback` → `claimYield` → `withdraw` sequence in which the attacker's BEAN balance at the end does not exceed the pre-deposit balance (e.g., because `withdraw`/`claimYield` enforces a lock or because `distributeYield` excludes newly deposited balances). At the pinned deployed code and block the test above shows the sequence succeeds and pays the attacker 72.00422268570135 BEAN.

## Skills used

`nemesis-auditor` (iterative Feynman/State loop on Staking↔Treasury↔GridMining coupled state: `totalStaked ↔ accYieldPerShare ↔ userRewardsDebt`, `vaultedETH ↔ Treasury balance ↔ Staking yield`), `state-inconsistency-auditor` (mutation paths for `deposit/withdraw/claimYield/sowBean/distributeYield/executeBuyback`; found no missing counterpart but the instant distribution coupled to latest stake allows JIT entry), `feynman-auditor` (purpose/ordering questions on `_updateRewards`, `_distributeYield` and `executeBuyback`; verified the timing gate and economic capture).
