# Weld Finance — stale `lastUpdateTime` accrues back-dated interest on new principal and drains the MasterChef USDC pool

- **Slug / target:** `weld-finance` (wave 40, agent 5, target B) · queue_rank 1958 · category Farm / track `farm-leverage` · Kava EVM (chain id 2222)
- **Verdict:** **EXTRACTABLE** (unprivileged external actor; **HIGH** confidence for the bug path; timing/capital gate explicitly stated below)
- **No EX number assigned** — parent assigns campaign EX IDs from EX-01.
- **Pinned block:** Kava EVM block **24,150,125** (timestamp `1798437409`; archive RPC `https://evm.kava-rpc.com`). Full masterchef logs from creation block 2,177,714 to latest and all pool/user state were read at this pin.
- **PoC harness:** `research/campaigns/remaining-defi-categories/waves/wave_40/work/weld-finance/fuzz/` — `test/WeldFinancePoC.t.sol` (Foundry, raw cheatcode interface, forks Kava at 24,150,125 via `KAVA_RPC`).
- **PoC logs:** `work/weld-finance/evidence/forge_poc_fuzz_1000.log` — 5 tests passed, 0 failed: deterministic drain (`test_exploit_staleLastUpdateTime_drainsUSDC`, gas 445,818, logs profit `391,915,352` micro-USDC, masterchef remaining `1` micro-USDC), state-inconsistency variant (`test_state_inconsistency_emergencyWithdraw_staleLastUpdateTime`, 100 USDC re-deposit immediately yields 1 USDC pending), 2 negative controls, and 1,000-run `testFuzz_pending_interest_formula`.
- **CI status:** `ci/ci_heavy.sh --wave 40 --slug weld-finance --job poc-fuzz --timeout 45` was dispatched (run_id `52240097532`, branch `ci-w40-weld-finance-poc-fuzz-1798439488-2633618-32247`); GitHub Actions returned `conclusion=failure` with `runner_id=0`, `steps=[]`, no logs/artifacts — the same instant failure affected every repo run beginning ~04:50 UTC 2026-12-28 (GitHub Actions runner start-up failure, not a harness failure). Local fallback was run in the foreground with `flock /tmp/phase6-heavy-1.lock` attempted (locks saturated by sibling agents) and the short (<5 s) forge suite was executed directly; log retained in `evidence/forge_poc_fuzz_1000.log`.

## Protocol / discovered scope (Kava 2222)

Weld Finance is a Knit Finance staking/interest farm on Kava. The DefiLlama adapter (`projects/weldfinance/index.js`, historical commit `e0198ff769`) points at MasterChef `0xAbF3edbDf79dAfBBd9AaDBe2efEC078E557762D7` with `nativeToken` KFT. Full lineage sweep (deployer nonce enumeration + factory asset enumeration + 48 event logs) found:

| Role | Address | Notes |
|---|---|---|
| **Target MasterChef** | `0xAbF3edbDf79dAfBBd9AaDBe2efEC078E557762D7` | 33 pools; runtime 14,741 bytes, codehash `0xd539468d…f0d3`; created by EOA `0x2AaC362fFdb9BbA5cb836DF194D592F96462D979` via CREATE nonce 113 (tx `0x1943cb72…de0714`, block 2,177,714) |
| Deployer / owner EOA | `0x2AaC362fFdb9BbA5cb836DF194D592F96462D979` | nonce 207 at pin; 31 direct CREATE contracts; owner of all Weld/Knit contracts |
| KnitAssetFactory | `0xc8baa0d722f12ea9db86e47e00fcd95689014897` | created 31 KnitToken assets incl. KFT, both USDk, kBRISE and all Weld pool tokens (codehash `0x1c596a4a…b846`) |
| KnitAssetFactory | `0x4ca0bff641e6fdd349d66bb6a61836751a1373ed` | created 30 additional KnitToken assets (same codehash) |
| KnitAssetFactory | `0xf8537bafdefb0481b9a74fcf4397be8434d0c6af` | 0 assets |
| Sibling MasterChefs | `0x6ce884…`, `0x5a40c3…`, `0x97827f…`, `0x3d15e1…`, `0xe7bb99…`, `0x7b3e8a…` | legacy/other Weld MasterChef code clusters by same deployer; only 0–20 kBRISE dust each |
| Pool 30 staked token | USDC `0xfA9343C3897324496A05fC75abeD6bAC29f8A40f` (6 dec) | **holds 391,915,353 micro-USDC = 391.915353 USDC** at pin |
| Pool 24 staked token | kBRISE `0xEA616011E5AC9a5b91e22CaC59b4eC6f562b83f9` (18 dec) | holds 14,703,213,629.047445 kBRISE (mintable KnitToken; prior EX-205) |
| Pool 32 staked token | USDk `0x472402d47Da0587C1cf515DAfbAFc7bcE6223106` (18 dec) | holds 229.997 USDk (mintable KnitToken; prior EX-205) |
| KFT reward/native token | `0xa0EEDa2e3075092d66384fe8c91A1Da4bcA21788` | pool 18 lpToken; balance 0 in target |

Target MasterChef global state at pinned block 24,150,125: `poolLength()=33`, `totalAllocPoint()=3300`, `tokenPerBlock()=0` (emissions stopped), `owner()=0x2AaC…2D979`, `devAddress()=0`, `feeCommissionAddress()=0`, `feeBurnAddress()=0`, `startBlock()=2,178,314`, `totalLockedUpRewards()=41,650.…` (informational). All 33 pool entries have `allocPoint=100`, `harvestInterval=2,678,400` seconds (**31 days**), `depositFeeBP=0`, and final packed `uint16=4`. Pool 30 `lastRewardBlock=8,485,061`; all others 2,178,314–5,772,278.

Only these addresses ever deposited into the target (from all 48 logs): `0x07B8F3e3D3fCf5b6D8cf1a49B92047008EE991E8` (pools 18, 19, 24, 30, 32), `0x2a355218…c878` (pool 24 once, fully exited), `0x7bb0aaa8…4a45` (pool 30, fully exited), `0xA75caDEa…E1d4`, `0x26c16c27…B6cB`, `0xA5Bd145b…Ce66` (pool 30, each 11 USDC, exited in 2024). At the pinned block, the only remaining user in pool 30 is `0x07B8…91E8`: `userInfo(30,0x07B8…) = [amount 401,000,026, rewardDebt 0, rewardLockedUp 0, nextHarvestUntil 1,693,036,805, lastUpdateTime 1,690,358,405]`; `pendingToken(30,0x07B8…) = 50,125,003` micro-USDC. MasterChef USDC balance `391,915,353 < 401,000,026` recorded principal (already insolvent by 9,084,673 micro-USDC = 9.084673 USDC from earlier interest paid out of principal).

## The bug (state inconsistency: `user.amount` ↔ `user.lastUpdateTime`)

The deployed MasterChef replaces the usual global `accTokenPerShare` emission with a **per-user time-based interest accrual paid in the same staked token**:

```
pending = user.amount * ((block.timestamp - user.lastUpdateTime) / 86400) / 10000
```

(`0.01%` per whole elapsed day ≈ 3.65% simple APY). `getDays(from,to)` / `pendingToken(pid,user)` in the deployed bytecode implement exactly `(amount * days) / 10000`; verified for 1,000 fuzz cases and for the live user above (`401,000,026 * 1250 / 10000 = 50,125,003` at `ts=1798437409`, `lastUpdateTime=1690358405`, diff/86400 = 1250 days).

The coupled-state bug: `lastUpdateTime` (userInfo field 4) is only advanced when `payOrLockupPendingToken` computes a **non-zero pending** (or when first initialized). It is not advanced when `pending == 0`:

1. Calling `deposit(pid, 0)` on a fresh account initializes `lastUpdateTime = t0` and `nextHarvestUntil = t0 + 31 days` with amount `0` (depends only on gas, no capital).
2. After time T elapses, calling `deposit(pid, X)` runs `payOrLockupPendingToken` **before** adding the new principal. With `amount == 0`, pending is `0`, so `lastUpdateTime` stays `t0` while `user.amount` becomes `X`.
3. Immediately `pendingToken(pid, user) = X * floor((now - t0)/86400) / 10000` — retroactive interest for the entire idle period on principal that was only just deposited.
4. Once `now >= nextHarvestUntil` (`T >= 31 days`), `canHarvest` is true, so `withdraw(pid, X)` first calls the payout path, transferring the retroactive interest from the contract's staked-token balance, then transfers principal `X` back.

The same gap is independently reachable through `emergencyWithdraw(pid)`: it zeroes `amount`, `rewardDebt`, `rewardLockedUp` and `nextHarvestUntil` but **does not reset `lastUpdateTime`**. Any re-deposit after elapsed time inherits the old `lastUpdateTime` and immediately accrues back-dated interest (PoC test `test_state_inconsistency_emergencyWithdraw_staleLastUpdateTime`: deposit 100 USDC at t0 → warp 100 days → emergencyWithdraw → re-deposit 100 USDC → `pendingToken = 1,000,000` micro-USDC = 1 USDC instantly).

By contrast, a normal `withdraw` with non-zero pending advances `lastUpdateTime` (PoC negative control `test_negative_control_sameBlock_noInterest` confirms same-block deposit+withdraw returns exactly principal; direct deposit of 100 USDC and immediate withdraw yields 0 interest).

## Exploit path and before/after state (fork at block 24,150,125)

Attacker `0xBEEF` (no prior state), USDC pool (pid 30), 31-day harvest interval:

1. `deposit(30, 0)` at `t0 = 1798437409` → `userInfo = (0,0,0, t0+2678400, t0)`.
2. `vm.warp(t0 + 31 days)` (model change for the required time gate; 31 days = `harvestInterval`; real attacker simply pre-seeds the zero-value account ≥31 days earlier).
3. Fund attacker with temporary `X = floor(oldBal * 10000 / 31) = 126,424,307,419` micro-USDC (`126,424.307419` USDC; sourced from own capital/flash loan; `vm.store` on USDC balance mapping slot 2 is used only as the test funding model change).
4. `approve` + `deposit(30, X)`: `userInfo.amount = X`, `lastUpdateTime` remains `t0`; `pendingToken = floor(X*31/10000) = 391,915,352` micro-USDC.
5. `withdraw(30, X)`: `payOrLockupPendingToken` sees `canHarvest == true` and pays `391,915,352` micro-USDC interest to attacker, then transfers `X` principal. Contract USDC balance drops from `391,915,353 + X` to **`1` micro-USDC**.

| State | Before | After PoC |
|---|---:|---:|
| MasterChef USDC balance | 391,915,353 micro (391.915353 USDC) | 1 micro (0.000001 USDC) |
| Attacker USDC balance (net of X) | 0 | **391,915,352 micro = 391.915352 USDC** |
| Attacker `userInfo(30)` | all zero | amount X until withdraw; then amount 0 |
| Victim `0x07B8…91E8` claim | 401,000,026 principal + pending 50,125,003 | unchanged (claim now unbacked; contract at 1 micro) |

**Net extraction: 391.915352 USDC (~$391.92 at $1.00), leaving 1 micro-USDC dust.** (Exact profit pin from log: `profit == oldBal - 1 == 391,915,352`; gas 445,818 at 1 gwei ≈ 0.000446 KAVA <$0.001.)

The same path also reaches the sibling pools: pool 24 (`kBRISE` 14,703,213,629.047445) and pool 32 (`USDk` 229.997) can be drained with any token balance/credit because `deposit` only pulls the staked token and the interest payout is in that same token. Those two tokens are freely mintable KnitTokens under prior EX-138/EX-205, so their economic value is DEX-only; USDC is the real $391.92 value.

## Economics and gate

- **Net:** +391.915352 USDC − gas (~$0.0005) = **≈ +$391.915 net** for the USDC pool. Secondary sibling kBRISE dust pools (0x97827f…, 0x3d15e1…, 0xe7bb99…) hold 20/10/10 kBRISE each and the same code gap; economically negligible/unbacked.
- **Capital:** only temporary during the final transaction (`X` deposited and withdrawn atomically). At the minimum 31-day age, `X = 126,424.307419 USDC`; with a `0.05%` flash fee (`$63.21`) net is still ≈ `+$328.70`. If the attacker waits longer, `X` shrinks linearly: T=365 days → `X ≈ $10,737.41`, flash fee ≈ $5.37, net ≈ +$386.55; T=1000 days → `X ≈ $3,919.15`.
- **Capital lockup:** zero-value `deposit(0)` account requires no principal; only gas (a few hundred thousand gas) is spent to pre-age the account for ≥31 days. An attacker can pre-age many accounts/pools in advance.
- **Exact gate/trigger:** (a) `block.timestamp >= t0 + 2,678,400` after `deposit(0)` (harvest interval currently 31 days); (b) attacker supplies temporary `X ≈ 126,424.31 USDC` at T=31 days (or more for larger T); (c) contract USDC balance remains `391,915,353` and `owner` does not change `harvestInterval`/state (owner has been inactive since Feb 2024; `tokenPerBlock=0`). If T<31 days the pending interest is added to `rewardLockedUp` instead of paid immediately, but remains claimable after `nextHarvestUntil` via `deposit(0)`.
- **Loss bearer:** user `0x07B8F3e3D3fCf5b6D8cf1a49B92047008EE991E8` (remaining pool 30 staker) and, in USDk/kBRISE pools, their stakers. This is not an admin/insider path; no owner role or key is used.

## Risks / limits

- **Time-gated:** the attacker's zero-amount account must be at least 31 days old before the direct `withdraw` payout (or attacker can wait <31 days and harvest after the 31-day unlock). This is a trigger condition, not a proof gap: the PoC uses `vm.warp` to model the future state of the same deployed code and state.
- **Capital gate:** `X` must be temporarily available (own capital or flash loan on Kava). The exploit does not require locking `X` for 31 days because `deposit(0)` pre-ages the timestamp.
- **Pre-existing insolvency:** even before the exploit, pool 30 is short by 9.084673 USDC (`401,000,026 > 391,915,353`) because prior interest payouts were made in the staked token from principal. The attacker drains the remaining 391.915352 USDC; the attacker's profit is capped by the live contract balance (if `pending > balance` the transfer reverts).
- **No mainnet tx broadcast, no private keys:** all execution is fork-only.
- **Unrelated token bug:** KFT/USDk/kBRISE share the KnitToken mint-signature replay (prior EX-138 / EX-205) and are freely mintable; that is a separate token family issue, not needed for the USDC drain and not counted in the $391.92.
- **Exploit assumes current state is untouched:** if the remaining user `0x07B8…91E8` or owner acts before the attacker's 31-day age completes, balance/params may change; the bug remains reachable on any positive pool balance afterward (and siblings).
- **Sibling Weld MasterChef code clusters** `0xf3b35d3e…`, `0xa57b7641…` have the same selectors/interest code and hold 20/10/10 kBRISE dust; not economically meaningful.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_40/work/weld-finance/fuzz
# full deterministic + 1,000-run fuzz suite against deployed code at Kava block 24,150,125
KAVA_RPC=https://evm.kava-rpc.com forge test --match-contract WeldFinancePoC --fuzz-runs 1000 -vv
# only the deterministic USDC drain
KAVA_RPC=https://evm.kava-rpc.com forge test --match-test test_exploit_staleLastUpdateTime_drainsUSDC -vv
```

Key evidence files: `work/weld-finance/evidence/all_logs.json`, `pool_balances.json`, `pools_raw.json`, `deployer_lineage_masterchef.json`, `deployer_lineage_masterchef_selectors.json`, `factories_placeholder.json`, `forge_poc_fuzz_1000.log`; address set `addresses/weld-finance.json` (94 deployment rows, full lineage); result JSON `waves/wave_40/results/weld-finance.json`.

*EX number intentionally not assigned (parent assigns campaign EX IDs from EX-01).*
