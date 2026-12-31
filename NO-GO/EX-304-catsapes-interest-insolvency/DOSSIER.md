# CatsApes — stale lastInterestPaidTimestamp retroactively accrues 31 days of unfunded interest and drains the MasterChef principal

- **Protocol:** CatsApes (DefiLlama category Gaming, queue rank 2005, TVL reported 0)
- **Chain:** Kava (chain_id 2222)
- **Target contract:** `0x85602B00C9bd973B1Afb66EC140A62480CF812d3` (verified `MasterChef.sol`, solc 0.6.2, Sourcify runtimeMatch=match, runtime 9142 bytes, keccak256 `0xc9657bd58af8fba5c3419c7f3d663968e67ddfcb68041a781b0281651c94a802`), pinned block **24151087** (timestamp 1798442950)
- **Related discovery only:** Polygon CATS token `0x38B501279F1b78f2aA8F2117Bf26f64252fe3F2f` (fixed 10M supply, no DEX pairs; not affected). Deployer Kava `0x0071784AC248F5f4E11C0D258b693D5bAcDbC013` (nonce 9, one creation).
- **Verdict:** EXTRACTABLE (MEDIUM — deterministic bug/PoC, small $ value and 31-day seed warm-up gate; capital itself locked only ~2 h, reducible to one block).
- **Dossier path:** `extractables/catsapes-interest-insolvency.md`
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_41/work/catsapes/fuzz/` (`src/MasterChef.sol`, `test/CatsApesMasterChef.t.sol`, `check_equivalence.py`, `evidence/forge_test.log`, `evidence/equivalence.log`, `evidence/state_pin.json`)

## 1. State at the pinned block

MasterChef is a 4-pool staking contract holding the pool's own staked token as principal and paying "interest" in the same token:

| Pool | lpToken | allocPoint | harvestInterval | depositFeeBP | interestRate | on-chain balance |
|---:|---|---:|---:|---:|---:|---:|
| 0 | WKAVA `0xc86c…225b` | 100 | 2,678,400 s | 0 | 8 | 0 |
| 1 | DAI `0x7652…9C61` | 100 | 2,678,400 s | 0 | 8 | 1.008632007521851693 DAI |
| 2 | USDC `0xfA93…A40f` | 100 | 2,678,400 s | 0 | 8 | **95.183183 USDC (95,183,183 units)** |
| 3 | USDT `0xB44a…663C` | 100 | 2,678,400 s | 0 | 8 | 1.552397 USDT |

- `tokenPerBlock = 0`; `totalLockedUpRewards = 64,815,030` (64.815030 USDC locked, not yet paid).
- USDC pool users at pin:
  - `0x07B8F3e3D3fCf5b6D8cf1a49B92047008EE991E8`: `amount = 88,000,000` (88 USDC), `rewardLockedUp = 64,815,030` (64.815030 USDC), `nextHarvestUntil = 1685031666`, `lastInterestPaidTimestamp = 1684954551`. At timestamp 1798442950 elapsed days = 1313, pending = 24.264240 USDC; total claim = 177.079270 USDC.
  - `0x2B185C762F6Fb49a07116EC06B238B58Fe2BeC53`: `amount = 7,183,183` (7.183183 USDC), elapsed days 1249, pending = 1.884077 USDC; total claim = 9.067260 USDC.
- **Insolvency at pin:** sum of recorded claims = 186,146,530 units (186.146530 USDC) against contract USDC balance 95,183,183 units (95.183183 USDC) — **shortfall 90.963347 USDC**. The contract has no reward token/reward funding; `payOrLockupPendingToken` pays interest out of the same `lpToken` balance that is depositors' principal.

## 2. Bug (state inconsistency + unfunded interest)

`deposit()` calls `payOrLockupPendingToken()` **before** adding `_amount` to `user.amount`. Inside `payOrLockupPendingToken()`:

```solidity
uint256 pending = getAccInterest(pool, user);
if (canHarvest(_pid, msg.sender)) {
    if (pending != 0 || user.rewardLockedUp != 0) { ... user.lastInterestPaidTimestamp = block.timestamp; safeTokenTransfer(...); }
} else if (pending != 0) {
    user.rewardLockedUp = user.rewardLockedUp.add(pending);
    user.lastInterestPaidTimestamp = block.timestamp;
    ...
}
```

`getAccInterest` computes `passedDays = (block.timestamp - user.lastInterestPaidTimestamp)/86400` and multiplies by `perDayInterest = (interestRate * 1000)/365` and the **current** `user.amount`.

If a user makes a tiny seed deposit of `1` micro-USDC at `t0`, `lastInterestPaidTimestamp = t0` and `nextHarvestUntil = t0 + 2,678,400`. On any later `deposit()` **before** `nextHarvestUntil`, `pending` on the tiny amount rounds down to 0 (for up to 31 days: `30*21*1/1000/100 = 0`), so the `else if (pending != 0)` branch is not taken and `lastInterestPaidTimestamp` stays at `t0`. The deposit then adds a large amount `A` to `user.amount`. Once `block.timestamp >= nextHarvestUntil`, `canHarvest` is true and `getAccInterest` applies **all 31 elapsed days (since t0)** to the newly added `A`, even though `A` was deposited just before expiry. The coupled state (`user.amount` vs `user.lastInterestPaidTimestamp` / accrual start) is desynchronized.

With `interestRate = 8`, `perDayInterest = floor(8*1000/365) = 21`; 31-day pending on principal `X` is `floor(31*21*X/1000/100) = floor(0.00651*X)`.

## 3. Exploit path and before/after state

1. `deposit(2, 1)` at `t0` (seed 1 micro-USDC). Wait 31 days (capital at risk ≈ 0).
2. At `t0 + 2,678,400 - 7,200` (2 hours before `nextHarvestUntil`), `deposit(2, 14,620e6)` — 14,620 USDC. `pending` on the 1-unit seed is 0, so `lastInterestPaidTimestamp` remains `t0`; `user.amount = 14,620,000,001`.
3. At `t0 + 2,678,400 + 1`, `deposit(2, 0)`. `canHarvest` true; `pending = floor(31*21*14,620,000,001/1000/100) = 95,176,200` units = **95.176200 USDC**. `safeTokenTransfer` pays it from the contract's USDC balance; `nextHarvestUntil` resets.
4. `withdraw(2, 14,620,000,000)` returns the 14,620 USDC principal; `user.amount` leaves the 1-unit seed.

| State | Before | After | Delta |
|---|---:|---:|---:|
| MasterChef USDC balance | 95.183183 USDC | 0.006984 USDC | −95.176199 USDC |
| Attacker USDC balance | 20,000.000000 (test) | 20,095.176199 | **+95.176199 USDC** |
| Existing user claims | 186.146530 USDC | ≤0.006984 recoverable | −186.139546 USDC |
| Capital locked after seed | — | 14,620 USDC for ~2 h (can be 1 block by depositing just before `nextHarvestUntil`) | negligible |

Gas on Kava is ~0.0001–0.0003 KAVA per tx (order $1e-5), no flash loan required (capital is returned in the same sequence; a 2 h lock of 14,620 USDC has opportunity cost ≈ $0.12/day at 5% APR), and 14,620 USDC can be sourced from the attacker's own funds or a short-duration flash/atomic loan if harvest/withdraw are sent in sequence after the seed matures. **Net profit ≈ 95.18 USDC** (bounded by the current 95.183183 USDC contract balance; scales with any future principal deposited into USDC/DAI/USDT/WKAVA pools). The 31-day seed warm-up is a timing gate, not a capital lock (seed is 1 micro-USDC).

## 4. Falsifier

The finding is falsified by any on-chain observation at block 24151087 that (a) MasterChef USDC balance is 0 or ≤ dust, or (b) pool 2 `interestRate == 0` or `harvestInterval == 0`/`> 2^32` changing the pending formula, or (c) current `MasterChef.sol` runtime differs from `0xc9657bd58af8fba5c3419c7f3d663968e67ddfcb68041a781b0281651c94a802` (e.g. `deposit()` resetting `lastInterestPaidTimestamp` whenever `lastInterestPaidTimestamp != 0`), or (d) the contract holding a separate funded reward pool that covers accrued interest without touching principal. None holds at pin: `getAccInterest` reads stored timestamp with only the branch updates above; `USDC.balanceOf(MasterChef)` is 95,183,183 and `tokenPerBlock=0`.

## 5. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_41/work/catsapes/fuzz
FOUNDRY_FUZZ_RUNS=1000 forge test \
  --match-test "test_exploit|testFuzz_|test_control|test_known_positive" -vv
python3 check_equivalence.py
```

Observed in `evidence/forge_test.log` (local run; GitHub Actions attempt run 52252349997 failed before job start with GitHub billing annotation `The job was not started because recent account payments have failed or your spending limit needs to be increased`):
- `test_exploit_retroactive_interest` PASS
- `testFuzz_exploit_retroactive_interest(uint64)` PASS 1000 runs
- `test_control_no_seed_no_immediate_profit` PASS
- `test_known_positive_control_fires` PASS
- `equivalence.log`: compiled runtime 9142 bytes vs live 9142 bytes; metadata-stripped executable code **byte-for-byte identical (9088 bytes, keccak `0xa17f770784b669a5a3813e2121369cf22c2426c9d4a69ec09f09f47e76a3a40e`)**; only the trailing 53-byte Solidity metadata/IPFS CID differs (Sourcify runtimeMatch=match independently verifies the source).

## 6. Risks / limits

- Max immediate extraction is the dust pool balance (95.183183 USDC at pin, plus 1.008632 DAI / 1.552397 USDT / 0 WKAVA across the other pools); tiny in USD.
- The seed branch needs a 31-day wait before the large deposit; if other users harvest in between, the attacker can still act on their own `lastInterestPaidTimestamp` independently — the bug is per-user and unaffected by other users' activity except for contract balance.
- Attacker's large deposit temporarily raises contract balance so the harvest succeeds; if the contract were empty, the exploit yields no profit but `safeTokenTransfer` would cap at balance.
- The root cause is two-fold: (1) stale `lastInterestPaidTimestamp`/`user.amount` coupling in `payOrLockupPendingToken`/`deposit`; (2) interest paid from principal with no reward funding (`tokenPerBlock=0`).
