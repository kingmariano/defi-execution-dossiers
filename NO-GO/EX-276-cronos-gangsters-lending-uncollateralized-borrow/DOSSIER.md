# Cronos Gangsters — uncollateralized `borrow()` drains lending pool (EXTRACTABLE, no EX number assigned)

- **Protocol:** Cronos Gangsters (DefiLlama slug `cronos-gangsters`, Farm, Cronos chain id 25)
- **Chain:** Cronos mainnet (chain id 25)
- **Affected contract:** `0xBAeBA7c295a0d77a913598E351993Ff576E20aD3` (deployer-created lending/credit pool; runtime 7,460 bytes; owner `0xaA3C5749628610fF410EF9133a4ac4f58e9A52eA`; verified by explorer / Blockscout as contract type 20; source unverified; selector set resolved via OpenChain/4byte)
- **Related token:** GANG `0x4cE15b52a34dE6F62448fDBAdDF1dB4811DDC3EF` (Sourcify exact match `GANGToken.sol`, 1,000,000,000 GANG max supply)
- **Pinned block:** `114403909` (Cronos mainnet; snapshot `2026-12-28`)
- **Attacker start state:** arbitrary unprivileged address `0x000000000000000000000000000000000000bEEF`, **0 GANG**, **0 supplied/collateral**, never interacted with the contract.

## Bug

`borrow(address token, uint256 amount)` (selector `0x4b8a3529`) validates only:

1. `amount > 0` (`!amount`);
2. `poolLiquidity[token] >= amount` (`Insufficient pool liquidity`).

It then decrements `poolLiquidity[token]` by `amount`, records the debt (`userBorrowed[token][msg.sender] += amount`, `totalBorrowed[token] += amount`), and transfers `amount - fee` of `token` to `msg.sender` (fee = 30 bps via `feeBps = 30`).

There is **no check of `userSupplied`**, no collateral requirement, and **no LTV enforcement** despite the contract exposing `ltv() = 75`. `totalSupplied[GANG] = 0` at the pinned block, while `poolLiquidity[GANG] = 100,100 GANG` (contract GANG balance `100,100 GANG`). Any external account can call `borrow(GANG, poolLiquidity[GANG])` and receive `poolLiquidity * (1 - 0.003) = 99,799.7 GANG` for zero capital. The recorded unsecured debt is not backed by any collateral the protocol can seize.

## Path

1. Attacker has 0 GANG, `userSupplied(GANG, attacker) = 0`, `totalSupplied(GANG) = 0`, `poolLiquidity(GANG) = 100,100e18`, contract GANG balance = `100,100e18`.
2. Attacker calls `borrow(0x4cE15..., 100100e18)` (or any smaller amount; e.g. `1000e18` yields `997 GANG`).
3. Contract checks only pool liquidity, subtracts `amount` from `poolLiquidity[GANG]`, records `userBorrowed[GANG][attacker] = 100,100e18` and `totalBorrowed[GANG] = 100,100e18`, and transfers `99,799.7 GANG` to attacker.
4. Attacker keeps the GANG; contract retains only the 300.3 GANG fee (`feeBps=30`) and has `poolLiquidity[GANG] = 0`. A second borrow reverts (`Insufficient pool liquidity`).

## Before/after state (exact fork values, block 114403909)

| Field | Before | After `borrow(GANG, 100,100e18)` |
|---|---:|---:|
| attacker GANG balance | 0 | 99,799.7 GANG (`99799700000000000000000` wei) |
| contract GANG balance | 100,100 GANG (`100100000000000000000000`) | 300.3 GANG (`300300000000000000000`) |
| `poolLiquidity(GANG)` | 100,100 GANG | 0 |
| `totalSupplied(GANG)` | 0 | 0 |
| attacker supplied collateral | 0 | 0 |
| `userBorrowed(GANG, attacker)` | 0 | 100,100 GANG |
| `totalBorrowed(GANG)` | 0 | 100,100 GANG |

For the small probe `borrow(GANG, 1000e18)`: attacker delta = `997 GANG`, `userBorrowed(GANG, attacker)` = `1000 GANG`, `totalBorrowed(GANG)` = `1000 GANG`, `poolLiquidity(GANG)` = `99,100 GANG`, contract GANG = `99,103 GANG`.

## Economics

- **Attacker cost:** gas only. Foundry execution at pinned block consumed `207,267` gas for the full drain; at Cronos gas price ~`568,125,000,000` wei (`~0.000000000000000568 CRO/gas`), gas cost `~0.1177 CRO ≈ $0.0039` at CRO `$0.0332` (`0x` price source: explorer exchange rate).
- **Attacker proceeds:** 99,799.7 GANG. At the GANG/WCRO VVS pair `0x1f77938E1109E1Fc8e3dD697B95525303094Cb65` (pooled GANG `126,283,921`, WCRO `4,173.08`), GANG ≈ `3.30e-5 CRO` ≈ `$1.10e-6`; proceeds ≈ `$0.11`. Even at conservative spot pricing this is positive net after gas.
- **Gate:** zero capital, no collateral, no role, no signature, no allowlist, no timing/oracle condition; public one-transaction drain. Loss is bounded by the contract's 100,100 GANG pool liquidity (99,799.7 GANG immediately extractable).
- The 100,100 GANG balance is protocol value held by the lending cluster; value exists independently of DefiLlama's reported `$0` TVL (DefiLlama TVL counts only 0x2099/0xe546 staking/competition GANG and has no price feed for GANG).

## PoC path

- Harness/PoC: `research/campaigns/remaining-defi-categories/waves/wave_37/work/cronos-gangsters/fuzz/test/PoC_Lending.t.sol`
- Run (passes both tests):
  `cd .../work/cronos-gangsters/fuzz && forge test --fork-url https://cronos.drpc.org --fork-block-number 114403909 --match-path test/PoC_Lending.t.sol -vv`
- Fuzz property: `testFuzz_borrow_uncollateralized(uint96)` in the same file (`forge test --match-test testFuzz_ --fuzz-runs 1000`) verifies for random amounts in `[1, poolLiquidity]` that a zero-collateral caller receives `amount - amount*30/10000` GANG.
- CI note: two `bash ci/ci_heavy.sh --wave 37 --slug cronos-gangsters --job poc-lending...` dispatch attempts were rejected by GitHub Actions API with `HTTP 403: API rate limit exceeded for user ID 198447610` at `2026-12-28 04:16:03Z` / `04:17:34Z`; the same pinned-block Foundry test passed locally (`machine: prized`), and the error is recorded in `work/cronos-gangsters/evidence/ci_attempts.log`.

## Risks / notes

- The exploit is unprivileged and permissionless; any address can execute it in one call.
- No admin action is needed; `ownerWithdraw` and `setFeeBps` are owner-gated (tested: non-owner calls revert `!owner`).
- Other Cronos Gangsters value contracts were also audited (lineage complete: 135 deployer-created contracts, 44 runtime code-hash clusters). Secondary non-extractable observations: `CHEF` (`0x3713...`) `updatePool` leaves `accGangPerShare = 0`, so rewards are unclaimable (stakers' rewards are lost/stuck, no attacker gain); `GANGStaking V1/V2/V3` principal and reward cycles conserve value; `MasterChef V2` rewards work; `StakingRewards` (`0xdce0...`) `pendingReward` overstates massively and its owner staker drained the 21.65M GANG excess (owner-only stake; attacker pending = 0); airdrop claim contracts require a fee; bank/vault/game contracts are owner-withdraw-gated.
- Suggested fix: enforce collateral/LTV in `borrow`: require `userSupplied`/collateral value >= debt / ltv and price/oracle validation; do not permit borrowing against zero collateral; separate liquidity accounting from `poolLiquidity` subsidy.
