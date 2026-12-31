# Verified Credits — MasterChef pays 31-day "interest" in staked principal, enabling a 31-day capital-timed drain

- **Campaign / wave:** remaining-defi-categories, wave 40, agent 4 (target A, queue rank 1955)
- **Category / track:** Farm / `farm-leverage`
- **Chain:** Kava (chain id 2222, EVM co-chain)
- **Core address:** `0x0a3b0C346cEE826aa0eBEf78c1eBcB9BE07aD2eb` (MasterChef, direct deployment, no proxy)
- **Pinned block:** `24149930` (`0x5d8e36fcccc84ef2ab63d77113738f4d11e0d086b2cf250907a5b68a62cbaac0`, timestamp 1798436298)
- **Source:** Sourcify exact runtime match (MasterChef.sol, solc 0.6.2, optimizer 200, istanbul); copy at `research/campaigns/remaining-defi-categories/waves/wave_40/work/verified-credits/MasterChef.sol`
- **Verdict:** EXTRACTABLE — confidence HIGH (PoC executed on a Kava fork against deployed code at the pinned block)
- **EX number:** not assigned (parent assigns campaign EX IDs)

## 1. Bug

`MasterChef` is a SushiSwap-style staking contract whose four pools stake external tokens (BNB, WKAVA, Multichain USDC, Multichain USDT) with `interestRate = 8`, `harvestInterval = 2,678,400 s` (31 days), `depositFeeBP = 0`, `tokenPerBlock = 0`. It does **not** hold or mint a reward reserve. Yet:

- `getAccInterest` (lines ~1194–1206) pays a per-day "interest" in the **same token that was staked**:
  `perDayInterest = interestRate * 1000 / 365 = 21`; `reward = floor(passedDays * 21 * user.amount / 1000 / 100) = floor(passedDays * 21 * user.amount / 100000)`.
- `payOrLockupPendingToken` (lines ~1158–1192) calls `safeTokenTransfer(pool, msg.sender, totalRewards)` on the **pool's own `lpToken` balance held by the contract**, i.e. the sum of all users' deposits, capped at the contract's current token balance.
- `safeTokenTransfer` (lines ~1208–1215) sends `min(_amount, pool.lpToken.balanceOf(address(this)))`.

There is no reward funding, so accrued "interest" is a claim on other depositors' principal. At the pinned block the contract is already insolvent: pool 2 (USDC) holds `948,670,924` units (948.670924 USDC) while recorded principal alone is `1,001,000,000` units (1,001 USDC) plus `270,924,570` units pending interest; pool 3 (USDT) holds `1,100,000` units while principal+pending is `24,554,774` units.

A fresh unprivileged address can exploit this directly: deposit `D` units into pool 2, wait the 31-day `harvestInterval`, then withdraw; `withdraw` runs `payOrLockupPendingToken` **before** returning principal, paying the accrued interest out of the contract's pre-existing USDC balance. Choosing `D = 145,725.180491 USDC` makes the 31-day reward `floor(31*21*D/100000) = 948,670,924` USDC units, equal to the entire pre-existing USDC balance; the principal `D` is then returned in the same transaction, leaving the attacker with the full `$948.670924` USDC and the contract with 0 USDC.

The same mechanism applies to pool 3 (USDT): `D = 168.970967 USDT` after 31 days yields `floor(651*168,970,967/100000)=1,100,000` units = the full 1.1 USDT contract balance (not included in the USDC PoC below but mathematically identical; bal verified at `1,100,000`).

The contract does not let a fresh user harvest faster than 31 days: `nextHarvestUntil` is set to `block.timestamp + harvestInterval` on first interaction and `emergencyWithdraw` resets it to 0, but the next `deposit` sets it to now+31 days before `canHarvest` can be true. A pre-existing EOA (`0x7bb0...`) has `amount=0` with `lastInterestPaidTimestamp=1688386739` (2023-07-03) and would be able to harvest ~1,200 days of interest on a fresh deposit after the 31-day `nextHarvestUntil`; that address is an EOA whose key is not controlled by the attacker, so it is not a permissionless shortcut. The 31-day lockup and working capital are the exploit gates.

## 2. Path

1. Attacker funds an EOA with ~145,725 USDC on Kava and approves `MasterChef` (`0x0a3b...`) to spend it.
2. `MasterChef.deposit(2, 145725180491)` at block timestamp `t`:
   - `payOrLockupPendingToken` sets `nextHarvestUntil = t + 2,678,400` and `lastInterestPaidTimestamp = t`; `user.amount` becomes `145,725,180,491`.
   - Contract USDC balance becomes `948,670,924 + 145,725,180,491 = 146,673,851,415`.
3. Wait `>= 2,678,400` seconds (31 days).
4. `MasterChef.withdraw(2, 145725180491)`:
   - `payOrLockupPendingToken` sees `canHarvest = true`; `pending = floor(31 * 21 * 145,725,180,491 / 100000) = 948,670,924`; `safeTokenTransfer` sends `948,670,924` USDC units to attacker.
   - `user.amount -= 145,725,180,491`; `safeTransfer` sends principal back.
   - Contract USDC balance ends at 0; attacker net gain = `948,670,924` units = **$948.670924**.
5. Optional: repeat with pool 3 (USDT) with `D = 168.970967 USDT` for a further `1.1 USDT` after the same 31-day wait.

## 3. Before / after state (pinned block 24149930)

| Item | Before attack | After attack |
|---|---:|---:|
| FARM USDC (`0xfA9343...`) balance | 948,670,924 units (948.670924 USDC) | 0 |
| FARM USDT (`0xB44a9B...`) balance | 1,100,000 units (1.1 USDT) | 1,100,000 (unless repeated) |
| FARM native KAVA | 2,000,000,000,000 wei (0.000002 KAVA) | unchanged |
| Attacker USDC balance | D (working capital) | D + 948,670,924 units |
| Attacker net PnL | 0 | **+948.670924 USDC** (~$948.67) |

USDC ledger/solvency at pin (reconciled to smallest unit, 6 decimals):

- FARM USDC balance: `948,670,924`
- Recorded `user.amount` sum: `0x07b8... = 1,000,000,000` + `0x2b185... = 1,000,000` = `1,001,000,000`
- Pending rewards (`pendingToken`) sum: `0x07b8 = 270,690,000` + `0x2b185 = 234,570` = `270,924,570`
- Total claims `1,271,924,570` vs balance `948,670,924` → already short `323,253,646` units (principal alone short by `52,329,076` units).
- USDT pool 3 balance `1,100,000`; principal `1,100,000`; pending `23,454,774` (including 23,192,631 `totalLockedUpRewards`); short `23,454,774` units.
- Other parameters: `tokenPerBlock = 0`, `startBlock = 4,760,555`, `totalAllocPoint = 400`, `depositFeeBP = 0`, `commission = 0`, `forBurn = 0`, `devAddress/feeCommissionAddress/feeBurnAddress = 0x0`, owner `0x245809...` EOA, no proxy/implementation.
- Price assumption: 1 USDC/USDT = $1. Kava gas at ~$0.0277/KAVA and sub-cent gas per tx; two transactions cost well under $0.01 (PoC fork gas ~333k total; eliminate from net).

## 4. Economics and gates

- **Profit:** `+948.670924 USDC` from pool 2 per attack (bounded by contract's residual USDC); `+1.1 USDT` additionally from pool 3 if repeated; contract native value negligible.
- **Capital:** `145,725.180491 USDC` deposited; returned in full at exit. Working capital locked ~31 days.
- **Timing gate:** `harvestInterval = 2,678,400 s` (31 days) and `canHarvest` requires `block.timestamp >= nextHarvestUntil`; verified in `test_30dayWithdrawNoInterest` that 31 days minus 1 second pays no reward.
- **Net positive:** yes, after gas. Return on capital in 31 days is `0.651%` (≈7.665% annualized), but the source of yield is the contract's pre-existing depositor funds, not external reward funding; the payoff is limited by the ~$949 balance, so this is a one-shot drain of existing principal rather than a scalable yield farm.
- **Competition/risk:** existing depositor `0x07b8...` has a claim of 1000 USDC principal + 270.69 USDC pending; if they withdraw first, the residual USDC may be reduced (though their premium withdrawal also competes for the same 948.67 units). The attacker must act before the residual balance is drained or the owner adds/removes funds; at the pinned block the 948.670924 USDC is present.

## 5. PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_40/work/verified-credits/fuzz/`
  - `test/VerifiedCredits.t.sol` — `test_PoC_31dayDrain` (exact attack), `test_30dayWithdrawNoInterest` (timing gate control), `testFuzz_DeployedCodeProfit` (1000-run fork fuzz over `D in [1, DMAX]` asserting `gain = floor(651*D/100000)` and contract balance `B0 - gain`).
  - Fork target: `https://evm.kava-rpc.com`, block `24149930`. Exact source compiled with solc 0.6.2 produces runtime bytecode identical to on-chain code except the 32-byte metadata hash (18,196/18,282 hex chars identical; Sourcify exact runtime match).
- CI dispatch `ci/ci_heavy.sh ... --job pocfuzz` failed before runner start with GitHub billing/spending-limit annotation (run 52241318365, `runner_id=0`, no steps); local heavy fallback ran under `flock /tmp/phase6-heavy-1.lock`. See `work/verified-credits/evidence/ci-failure.txt` and `evidence/local-fuzz.log`.
- Manual reproduction: `cd research/campaigns/remaining-defi-categories/waves/wave_40/work/verified-credits/fuzz && forge test --match-test "test_PoC_31dayDrain|test_30dayWithdrawNoInterest" -vv`.
- Workspace-relative evidence: `waves/wave_40/work/verified-credits/evidence/state.json`, `evidence/ci-failure.txt`, `fuzz/test/VerifiedCredits.t.sol`.

## 6. Risks / caveats

- Kava public/archive RPC state was pinned at 24149930 and code/balance/owner cross-checked on `evm.kava.io` and `evm.kava-rpc.com`; subsequent deposits/withdrawals by existing users or owner could change the residual balance.
- The exploit requires a 31-day on-chain wait and ~145.7k USDC working capital; it is not atomic/flash-loanable. The 31-day wait is enforced by both `nextHarvestUntil` and `getPassedDays` (whole days).
- `emergencyWithdraw` does not update `totalLockedUpRewards` when zeroing `user.rewardLockedUp`, and there are existing stale users with old `lastInterestPaidTimestamp`; these are secondary accounting issues, not needed for the primary path.
- Verify the ERC-20 allowance/balance of the attacker's USDC on Kava; Multichain USDC (`0xfA9343...`) is an AnyswapV6ERC20 with mapping `balanceOf` at storage slot 2 (used in the fork PoC via `vm.store` to fund working capital; any Kava USDC holder/bridge liquidity can instead fund it).
