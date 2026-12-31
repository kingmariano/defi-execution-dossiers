# Nexter / Bhavish — BhavishBalancerVault share-mint denominator desync (EXTRACTABLE)

- **Target:** Nexter (`nexter`, queue rank 1145, Prediction Market, primary track `prediction-launchpad`)
- **Chain:** Polygon (chain id 137), pinned block **99566592**
- **Affected contract:** `BhavishBalancerVault` **0x8BA54959441124C315843057cA415DA0C815E161** (verified source, cluster `0x42ddc99c...`, 4 instances created by deployer `0x9728f7772f95a7346c22C831Ff6bAC565662d8dA`; only this instance is in the exploitable state).
  - Implementation: `contracts/Vault/BhavishBalancerVault.sol` + `contracts/Vault/BaseVault.sol` (verified on Etherscan V2 chain 137; runtime size 13555 bytes, codehash `0x42ddc99ca952606af7e494b0f2fe1033b15fb219f855f2a44bb126321046a23e`).
  - `assetPair = (bytes32("ETH"), bytes32("USD"))`, `paused = false`, `lossyWrapper = address(0)`, `lockPeriod = 0`, `withdrawFeeRatio = 0`, `performanceFeeRatio = 1` (0.01%).

## Bug
`BaseVault` uses **two different denominators** for the two directions of the vault share price:

- `convertToAssets(shares)` (used by `previewWithdraw` / `redeemShares`) divides by `vaultDeposit.shares` and uses **`totalAssets()` = `address(this).balance`**:
  `shares * totalAssets() / vaultDeposit.shares`
- `convertToShares(amount)` (used by `_depositToVault` to mint shares) divides by **`vaultDeposit.totalDeposit`**:
  `amount * vaultDeposit.shares / vaultDeposit.totalDeposit`

At the pinned block `totalAssets()` is **109.815303118527421585 POL** while `vaultDeposit.totalDeposit` is only **3.258822708961150279 POL** (`supply = 25,336,084.807757960464619840e18` shares): `A / D = 33.698x`. Total assets grew far above the stale `totalDeposit` ledger (claim/loss accounting and/or direct balance growth), so a new depositor is minted shares at the stale `D` price while redemptions are paid at the live `A` price.

`deposit(address _user, address _provider)` is callable by any EOA (caller must equal `_user`; no role, `whenNotPaused` is false, `totalDeposit + amount <= maxCapacity` where `maxCapacity = 10000e18`), and `withdraw(address _user, uint256 _shares)` is callable in the next block because `lockPeriod = 0` (`userLastDepositTime + 0 < block.timestamp`).

## Path / PoC
Harness: `research/campaigns/remaining-defi-categories/waves/wave_23/work/nexter/fuzz/test/ExploitNexter.t.sol` (Foundry, forks deployed Polygon code at block 99566592).

1. Attacker EOA (`0xBEEF`) starts with 1 POL.
2. `deposit{value: 0.1 ether}(attacker, address(0))`:
   - shares minted = `0.1e18 * 25,336,084.807...e18 / 3.258822708961150279e18` = **777,461,281,894,485,595,457,990** shares.
   - new `totalDeposit = 3.358822708961150279 POL`; new `totalAssets = 109.915303118527421585 POL`.
3. `vm.warp(block.timestamp+1); vm.roll(block.number+1)`, then `withdraw(attacker, shares)`:
   - `previewWithdraw` computes `perc = 100`, `amount = userDeposits = 0.1 POL` (basis), `redeemShares = shares * totalAssets / supply = 3.272435393070303122 POL`, `profit = 3.172435393070303122 POL`, fee = `profit * 1/10000 = 0.000317243539307030 POL`;
   - `assetAmount = 3.272118149530996092 POL` transferred to attacker;
   - `vaultDeposit.totalDeposit -= 3.272435393070303122` leaves `0.086387315890847157 POL` (no underflow); shares burned.
4. **Net profit = 3.172118149530996092 POL** (PoC log: attacker_start=1,000,000,000,000,000,000; shares_minted=777,461,281,894,485,595,457,990; attacker_end=4,172,118,149,530,996,092 wei; gas 289,324 in Forge test) (~$0.177 at ~$0.0558/POL), on 0.1 POL working capital, after the 0.01% performance fee (`0.00031724 POL` to `bhavishAdmin`). Polygon gas for two calls is ~0.001–0.011 POL, leaving net positive ~3.16 POL (~$0.176). Test assertion `bal1 > bal0 + 3 ether` passes.

Note the healthy-range constraint: because `_withdrawFromVault` does `vaultDeposit.totalDeposit -= redeemShares`, the maximum single deposit without underflow is `X <= D^2/(A-2D)` ≈ **0.1028 POL**; at the boundary the profit approaches `D` ≈ **3.2588 POL**. 0.1 POL is chosen to stay below this bound.

## Before / after (pinned block 99566592)
| item | before | after attacker cycle |
|---|---:|---:|
| vault native balance / `totalAssets()` | 109.815303118527421585 POL | 106.543184725456424463 POL (plus fee paid to admin) |
| `vaultDeposit.totalDeposit` | 3.258822708961150279 POL | 0.086387315890847157 POL |
| `vaultDeposit.shares` | 25,336,084.807757960464619840e18 | 25,336,084.807757960464619840e18 (attacker shares minted then burned) |
| attacker balance | 1.000000000000000000 POL | 4.172118149530996092 POL |

## Economics
- Net extraction: **3.172118149530996092 POL** (after 0.0003172435 POL protocol performance fee; gas not included in Forge test but estimated <0.011 POL).
- Profit source: existing vault holders' 109.815 POL backing diluted/appropriated by share over-mint at stale `totalDeposit = 3.2588 POL`.
- Gate: only requires EOA capital 0.1 POL and waiting one Polygon block (lockPeriod = 0); no flash loan, no privileged role, no oracle.

## Risks / notes
- If the operator/admin calls `performClaim` or otherwise changes `totalDeposit`/balance before the attacker's transaction, recompute `X = floor(D^2/(A-2D))`; exploit remains whenever `A > 2D` (currently 109.8 > 6.52).
- Other vaults in the 559-contract family were checked at pinned block: all other BhavishNativeVault/BhavishBalancerVault instances have `totalAssets <= totalDeposit` (ratios 0.10–1.00); no equivalent profitable route found. `BhavishNoLossBalancerVault` 0xbc236e... holds 1000 BGN with `totalDeposit = 0`, but `_withdrawFromVault` subtracts `redeemShares > totalDeposit` and reverts (funds locked, not attacker-extractable).
- Related secondary (non-realizable at pinned block): legacy `OddzPrediction` and old `BhavishPrediction` `refundUsers` do not set/check `amountDispersed`, so a bettor in a CANCELLED round can repeat-claim; however all current rounds are July/Aug 2022 (current round STARTED/ENDED old, no bettable/creatable round; `executeRound` reverts creating round +4 from old timestamp), so no unprivileged new bettor can enter; listed as residual risk, not relied on for this EX.
- Fix: mint shares with `totalAssets()` as denominator (or maintain `totalDeposit == totalAssets` invariant with full asset/liability reconciliation); never use a stale absent-asset ledger as the mint denominator.

## Reproduction
`cd research/campaigns/remaining-defi-categories/waves/wave_23/work/nexter/fuzz && forge test --match-path test/ExploitNexter.t.sol -vvv` — PASS at Polygon block 99566592; log in `evidence_nexter.log`, state summary in `../pinned_state.json`.
