# Flock Manager — permissionless JIT deposit/reinvest/withdraw captures accrued gauge/chef rewards (`FlockManagerVault` / `GigaFlockVault`)

**Status:** EXTRACTABLE (dossier only; no EX number assigned — parent assigns campaign EX IDs from EX-01)
**Target:** `flock-manager` (Flock Manager, queue rank 496, wave 10, agent 23)
**Primary track:** `farm-leverage` (Leveraged Farming)
**Chain:** Robinhood Chain (chain ID 4663)
**Pinned block:** `143439600` (2026-12-21; Foundry fork reports L1 block number `26679784`)
**Verdict:** EXTRACTABLE — confidence **MEDIUM** (own-capital + timing gate; deterministic deployed-code PoC)

## 1. Summary

Flock Manager is Ravenhood's auto-compounding LP vault layer plus a Tarot-core lending market that accepts the vault shares as collateral. Its `FlockManagerVault` and `GigaFlockVault` contracts stake underlying Velodrome/Giga LP in a gauge/chef and compound rewards on `reinvest()`.

Rewards accrue in the gauge/chef but are **not included in the vault's `totalBalance` / `exchangeRate()`**. When anyone calls `reinvest()`, the freshly harvested rewards are swapped to LP, added to the gauge, and socialized across **all shares existing at that moment** — with no lockup, no minimum holding period, and `WITHDRAW_FEE = 0`. `reinvest()` is callable by any EOA (`msg.sender == tx.origin || reinvestorEnabled[msg.sender]`) and pays the caller a 2% `REINVEST_BOUNTY` out of the harvest.

Therefore an unprivileged EOA can:

1. Deposit own LP just before a harvest: `deposit(X)` mints `X / exchangeRate_preHarvest` shares.
2. Call `reinvest()` from its EOA: harvests accrued rewards; attacker receives 2% bounty immediately and its new shares own `X/(B+X)` of the 93% remaining reward compounded into the vault (5% goes to `reinvestFeeTo`).
3. Call `withdraw(shares)`: receives the original capital back (fee 0, no lock) plus `X/(B+X) * 93%` of the harvested rewards.

At the pinned block, with `X = B` (capital equal to the vault's existing staked LP), the deployed-code fork PoC earns **$14.61** on the WETH/UP vault after one day of reward accrual and **$13.78** on the Giga evaUSDC/RVH vault. Using `X = 9B` on the UP vault (90% share) earns **$25.80** for ~$171.5k one-block capital. The combined both-vault 1-day profit with `X = B` each is **$28.38** on ~$24.0k recoverable capital.

The only reason this is not an atomic flash-loan extraction is the **`tx.origin` guard** on `reinvest()`: a smart-contract caller without `reinvestorEnabled` reverts, so the attacker must be an EOA using own/collateral LP capital. The capital is fully withdrawable in the same/adjacent block; the profit is paid by pre-existing vault depositors whose rewards are diluted.

## 2. Addresses (verified at block 143439600)

| Contract | Address | Notes |
|---|---|---|
| WETH/UP `FlockManagerVault` | `0x46a22e09662b952f952B4896281C6f1d28349c8D` | Verified source `FlockManagerVault` (24,228 B runtime, code hash `0x5de89069...`); `underlying` pool `0x8697bB63743678640710b1270E98772a29642B3c`; gauge `0x57101f7d45B6Acf5F9f01380110a54155a469E98`; `totalBalance = 807.554067986145209479 LP`, `totalSupply = 585.728252769646215194`, `exchangeRate = 1.378578198499449011e18`. |
| WETH/RVH `FlockManagerVault` | `0xe599c891839804292ed2776ccb7a6335f91bc459` | Verified source; same code hash; gauge `0xf0a1cd33e5245b4f894d9c2f5da9c84babdab0dd`; `totalBalance ~1907 LP`; low reward stream. |
| UP/USDG `FlockManagerVault` | `0x3ba2e57660ef84c8431b374d3684d2510f897ac0` | Verified source; same code hash; gauge `0xd36e2005469581c698b94140191feb62a200fc76`; 6-dec UP/USDG pool; `totalSupply ~84.58e8`. |
| Giga evaUSDC/RVH `GigaFlockVault` | `0x8f3ea5d1333971f38026e04747d985748385f645` | Verified source `GigaFlockVault` (22,991 B, code hash `0x47217668...`); underlying Giga pool `0xc27e13051340f51cf7ee281e3daf57e5e18fcef7`; chef `0xca4e6055811264c185c7b3851f775aa0933cd8d9`, pid 8; reward GIGA `0x5baaec1b70864f01dbdb747358ff59f2e2ccf7d5`; `totalBalance = 0.052181424170081094 LP`, `totalSupply = 0.039546987959759614`. |
| `FlockManagerVaultFactory` | `0x4c2302416bf50B4F11dDEE7A8feA2D1BA96d8EfE` | Verified; owner EOA `0x097ba31b7acffd75b909fc7bef2e55424d2dacdc`; `allVaultsLength() = 3` (UP/WETH, WETH/RVH, UP/USDG). |
| `GigaFlockVaultFactory` | `0x1955e758aDb00a75Bc1A471082254d13Ab8D1347` | Verified; owner EOA; `allVaultsLength() = 1`. |
| `FlockLend` `Factory` | `0x8F50BCb1f34D22adAe05955E1994b0153603cB16` | Verified; `allLendingPoolsLength() = 4` for the 4 v1 vaults; 4 `Collateral` + 8 `Borrowable` instances. |
| `FlockLendPriceOracle` | `0x601381a6029e0cbeed6219e3315f5c757f88a19b` | Verified; owner EOA; pair/oracle config admin-gated. |
| `FlockLendRouter` | `0x9c8791cd483a631037e198e91ddace44d6eadc41` | Verified; owner-created block 77,688,010; found from lineage and added beyond the DefiLlama adapter. |
| `BDeployer` / `CDeployer` | `0x6f154600e82e8ba5a9c33391432335d8db4821f3` / `0x4f60c1cb2426ebb8cbd57f1b9cdc097a0c8ed34c` | Verified; CREATE2 deployers for the 8 Borrowables / 4 Collaterals. |
| `FlockRewardSwapper` | `0xad1097eea2cfd8ea4ca011d7f409b873f3665251` | Owner-created, unverified; used by Giga vault for GIGA→LP reward swap. |
| v0 dust family | vaults `0xd911df76267184f67bf2b15acf7a7bda452704c1`, `0x68e58125a777b28d5de89a39f85d7b608e86c5d0`; factory `0xa6cc5d640d220bdb0fe5ad8cb793000401aad0ca`; lending Factory `0x922af25e8466e0386357a7ba371cc8f2b3464ca0`; oracle `0xb8823de2ab701764db63d6ca65f9b88771c4bb4c` (full list in `addresses/flock-manager.json`) | Earlier block 76.865M deployment. Dust/empty: vault `0xd911` `totalSupply = 2001 wei`, `totalBalance = 2002 wei`; v0 Borrowable0 WETH balance `100,261,479,558 wei`, Borrowable1 UP balance `1,390,783,045,226,456 wei`; other v0 balances zero. |

Full 41-row list and code-hash clusters: `research/campaigns/remaining-defi-categories/addresses/flock-manager.json`.

## 3. Bug and path

`FlockManagerVault` (and `GigaFlockVault`) accounting:

- `_update()` sets `totalBalance = gauge.balanceOf(address(this))` (or chef staked amount for Giga). This excludes rewards that have accrued in the gauge/chef but not been harvested/reinvested.
- `exchangeRate() = totalBalance * 1e18 / totalSupply`.
- `deposit(amount)` transfers LP to the vault and calls `mint(msg.sender)`:
  - `mint` stakes the LP, computes `mintAmount = gaugeDelta`, and mints `mintAmount * 1e18 / exchangeRate()` using the **pre-harvest** `totalBalance`.
- `reinvest()`:
  - `require(msg.sender == tx.origin || reinvestorEnabled[msg.sender], "FlockManager: NOT_ALLOWED")`.
  - `_getReward()` calls `gauge.getReward(address(this))` (Giga: `chef.harvest(pid)`), then:
    - `bounty = reward * REINVEST_BOUNTY / 1e18` (2%) sent to `msg.sender` (caller).
    - `fee = reward * REINVEST_FEE / 1e18` (5%) sent to `reinvestFeeTo` (`0x097ba...`).
    - remaining 93% swapped to underlying LP and deposited back into the gauge/chef, increasing `totalBalance` for **all** shares.
- `withdraw(shares)` transfers shares to the vault and calls `redeem(msg.sender)`: burns shares and sends `shares * exchangeRate() / 1e18` LP; `WITHDRAW_FEE = 0`; no lockup or pause.

There is no per-user reward debt, no lock/cooldown, and no check that a depositor existed before reward accrual. New shares minted immediately before `reinvest()` share in the harvest. The caller is additionally rewarded 2% of the entire harvest via the bounty.

**Attacker sequence (EOA):**

1. Observe accrued pending reward (`gauge.earned(vault)` / `chef.pendingReward(pid, vault)`); after any meaningful accrual (e.g. 1 day) call `deposit(X)`.
2. Call `reinvest()` directly from the EOA (or a whitelisted EOA), harvesting all pending rewards. Attacker receives the 2% bounty and its shares gain `X/(B+X) * 93%` of the remaining reward value.
3. Call `withdraw(shares)`. The withdrawal returns the original X plus the pro-rata share of compounded rewards; `WITHDRAW_FEE=0` means no cost/lock.

With `X = B` the attacker owns 50% of shares; with `X = 9B`, 90%. The attack does not change the vault's code or require any role.

## 4. Before / after state and PoC numbers (block 143439600)

Fork PoC: `research/campaigns/remaining-defi-categories/waves/wave_10/work/flock-manager/fuzz/test/FlockJit.t.sol`; logs in `.../fuzz/evidence/run_deterministic.log`.

### UP/WETH vault `0x46a2...`

- `B = totalBalance = 807.554067986145209479 LP`; `totalSupply = 585.728252769646215194`.
- Immediate pending at pin: `0.389470552035566398 UP`. With `X=B`, `reinvest()` pays `0.007789412599977695 UP` bounty and generates `0.000698783840947044 LP` LP gain (≈ $0.017 total; below gas, but positive).
- After `vm.warp(+1 days)`: pending = `330.293938158632997158 UP` (≈ $31.06 at $0.09404/UP).
  - `X = B = 807.554 LP` (capital ≈ **$19,060** at LP price $23.602653593495294):
    - attacker UP bounty: `6.605878764731926310 UP` (**$0.621**)
    - attacker LP gain: `0.592569139634492782 LP` (**$13.986**)
    - **net = $14.607**; final LP = X + 0.592569 LP; pending after = 0.
  - `X = 9B = 7,267.986611875306885311 LP` (capital ≈ **$171,544**):
    - shares minted = `5,271.554274926815937069`
    - attacker UP bounty: `6.605878764731926310 UP` ($0.621)
    - attacker LP gain: `1.066624451342084901 LP` (**$25.175**)
    - **net = $25.796**.

### GigaFlockVault `0x8f3e...`

- `B = 0.052181424170081094 LP` (≈ **$4,970** at LP price $95,236.19); `totalSupply = 0.039546987959759614`; pool LP supply = `0.052338361981443596 LP` so vault owns ~99.7% of the pool LP.
- Immediate pending at pin: `293.601894675254382137 GIGA`; with `X=B`: GIGA bounty `5.872037893505087642 GIGA`, LP gain `1,947,096,534,087 wei LP` (0.000001947 LP) → ≈ $0.193 total.
- After `+1 day`: pending = `21,035.387422019472384312 GIGA` (≈ $28.83 at $0.0013707/GIGA).
  - `X = B = 0.052181424170081094 LP` (capital ≈ **$4,970**):
    - attacker GIGA bounty: `420.707748440389447686 GIGA` (**$0.577**)
    - attacker LP gain: `138,610,404,869,090 wei LP` = `0.00013861040486909 LP` (**$13.201**)
    - **net = $13.777**.

### Combined

Using `X = B` on both vaults simultaneously (total capital ≈ **$24,030**), total 1-day profit ≈ **$28.385**; capital is recoverable immediately after withdrawal. After rewards accumulate for `t` days, attacker profit scales roughly linearly with accrued reward value and with `X/(B+X)`; with larger X it approaches 95% of the harvest (93% compounded share + 2% bounty).

## 5. Economics

- Reward streams at pin (approx.): UP/WETH vault ~329.9 UP/day × $0.09404 ≈ **$31.0/day**; Giga vault ~20,779 GIGA/day × $0.0013707 ≈ **$28.5/day**. Actual pending depends on time since last keeper harvest (tested 1 day).
- Attacker costs: gas for three EOA txs on Robinhood Chain (deposit/reinvest/withdraw); no protocol fee (`WITHDRAW_FEE=0`), no flash-loan fee (cannot use flash loans due to `tx.origin` on `reinvest`), capital is not locked and earns back on withdrawal. There is price exposure for the short holding period only (minutes/blocks); using the vault's own LP or borrowing LP externally with same-block repayment would eliminate it, but an EOA cannot atomically flash-borrow through a contract caller for `reinvest()`.
- Net positive after gas at 1-day accrual: $14.61 (UP vault, $19.1k capital), $13.78 (Giga, $5.0k capital), $28.38 combined ($24.0k). At `X=9B` on UP vault: $25.80 on $171.5k. Immediate pending at the exact pin is tiny (≤$0.02–$0.19 at `X=B`) and serves as the lower-bound/timing gate; attacker must wait for accrual or monitor pending and beat keepers, or scale X to capture >90%.
- Existing vault holders / LPs bear the loss: their accrued rewards are diluted by the attacker's freshly minted shares and the 2% caller bounty.

## 6. Risks / caveats

- **Timing/keeper race:** the attacker must call `reinvest()` before a keeper or another attacker harvests the pending rewards. If keepers harvest continuously, pending values remain small; the attacker can monitor mempool/pending and use large X or wait for periods without harvests. This is an explicit timing gate; no atomic flash loan can be used because `reinvest()` requires `msg.sender == tx.origin || reinvestorEnabled[msg.sender]`.
- **EOA-only path:** `tx.origin` guard blocks contract wallets and flash-loan contracts as reinvest callers. A contract could still hold deposited shares (deposit/withdraw unrestricted), but the EOA must call `reinvest()` directly, or the attacker must be the single whitelisted reinvestor EOA (`0xa84c57eab05079da5f94e92fadb5bf318c9bf827` for the UP vault; not the attacker).
- **Capital:** own LP capital equal to or greater than vault B is required; it is recoverable with no withdrawal fee. `X` can be sourced from the open Velodrome pool or borrowed from an external EOA lender outside the atomic path.
- **Slippage:** reinvest swaps subject to `_twapMinOut` with `TWAP_GRANULARITY=4` and `maxSlippageBps=500` (5%); normal execution in the test succeeded with positive LP gain. Large X only changes share ownership, not the swap amount (harvest amount is unchanged), so added slippage is negligible.
- **Privileged risk (excluded from EXTRACTABLE):** the entire protocol is controlled by a single EOA `0x097ba31b...` (factory owner can change fees/bounty/slippage, rescue non-core tokens, claim rewards; factories are `Ownable` with pending-owner transfer). That is centralized privileged control, not an unprivileged extraction path, and is recorded as a caveat in the result.
- `reinvestorEnabled` has one enabled EOA `0xa84c57eab05079da5f94e92fadb5bf318c9bf827` on the UP vault; the public EOA path (`tx.origin`) is sufficient and does not depend on it.

## 7. Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_10/work/flock-manager/fuzz
# Local proxy/cache for Robinhood Chain RPC (or use an archive RPC)
python3 ../raw/rpc_proxy.py 18623 "https://rpc.mainnet.chain.robinhood.com,https://robinhood.drpc.org" &
forge test --fork-url http://127.0.0.1:18623 --fork-block-number 143439600 \
  --match-test "test_jit_" -vv
forge test --fork-url http://127.0.0.1:18623 --fork-block-number 143439600 \
  --match-test testFuzz_jit_capture_scales --fuzz-runs 1000 -vv
```

Observed logs (evidence/run_deterministic.log): `5 passed; 0 failed` for `test_jit_up_vault_pinned_pending`, `test_jit_up_vault_after_1_day`, `test_jit_up_vault_large_capital_1_day`, `test_jit_giga_vault_pinned_pending`, `test_jit_giga_vault_after_1_day`.

Key assertions: `lpFinal > X` and `attacker UP/GIGA bounty > 0`; logging records `pending`, `LP gain`, `bounty`, `B`, `X`, `shares`. The test uses `deal(lp, attacker, X, false)` to simulate attacker-owned LP (capital gate) and `vm.prank(attacker, attacker)` for EOA semantics; no state change is broadcast (read-only fork).
