# Punk.Coffee — stale pre-upgrade claimed shares can be transferred and re-claimed (duplicate payout)

**Slug:** `punk.coffee` (queue rank 792, wave 16 agent 21)
**Chain:** BSC (chain id 56)
**Verdict:** EXTRACTABLE — confidence HIGH
**Primary contract:** PredictionMarket market #41 `0xbF47883c111f42E5709651aFA1c027503Ec0B237`
**Implementation:** current `0x5164352870eAb3076e92afCcce7F3526a2a14A5e` via `UpgradeableBeacon 0x0d5D1685c82E933fF0cB50454B2E10b32e40a157` (upgraded at block 71685205 from legacy `0xc33CF3279620564a01dEFE195E27916707C67216`)
**Pinned block:** 141000539
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_16/work/punk.coffee/fuzz/test/StaleClaim.t.sol`

## Summary

On 15 Dec 2025 the protocol upgraded the PredictionMarket implementation from `0xc33CF3…` to `0x5164…`.
The old implementation set `hasClaimed[msg.sender] = true` and paid winnings but **did not burn the
winning ERC-1155 shares**; share transfers were disabled at that time. The new implementation enables
ERC-1155 transfers and burns shares when a claim is made, but it does not reconcile the **stale shares
retained by addresses that already claimed under the old implementation**.

Therefore any address that claimed before the upgrade and still holds the (already-paid-for) winning
shares can transfer those stale shares to a fresh address. Because `hasClaimed` is keyed by address and
the fresh address has `hasClaimed == false`, `claimWinnings()` pays the same entitlement a **second time**
and burns the shares. This is a real, live duplicate payout from the unclaimed market pool and makes the
market insolvent for remaining legitimate winners.

## Live evidence (no model change)

- Market #41 (`0xbF47883c111f42E5709651aFA1c027503Ec0B237`) resolved with winning outcome `1`, endTime
  1761840025, `resolvedTime` 1761840032, `winningPool` 39.58875 USDT, `effectivePool` 40.5 USDT,
  `totalSharesByOutcome(1)` 35.5e18, `creatorFeeAmount` 0.405 USDT.
- Holder `0x8eA73656A890F600d1116028B29CfA9ba2AC169f` (EOA, no code) holds 5e18 winning shares.
- Archive state at **block 71685204** (one block before the implementation upgrade, beacon
  `implementation() == 0xc33CF3279620564a01dEFE195E27916707C67216`):
  - `hasUserClaimed(0x8eA7…) == true`
  - `balanceOf(0x8eA7…, 1) == 5000000000000000000` (5 shares)
  Thus the holder was already paid for these exact 5 winning shares under the legacy implementation,
  and the legacy claim left the shares in its wallet.
- At pinned block 141000539 (beacon `implementation() == 0x5164352870eAb3076e92afCcce7F3526a2a14A5e`):
  - `hasUserClaimed(0x8eA7…) == true`, `balanceOf(0x8eA7…,1) == 5e18`, market USDT
    balance `18247816901408450705` (18.247816901408450705 USDT).
  - `getClaimableWinnings(0x500000000F34216B6AFD1A32818115584A68a176) == 5575880281690140845`
    (another holder's valid unclaimed 5 shares).
  - `safeTransferFrom` is active in the deployed code: an unprivileged call with no approval/auth now
    reverts `ERC1155: caller is not token owner or approved` (the legacy runtime's
    `Token transfers are disabled` revert is gone).

## Exploit path

1. `0x8eA7…` (unprivileged EOA) calls
   `market.safeTransferFrom(0x8eA7…, freshAddress, 1, 5e18, "0x")`.
   New implementation permits the transfer; fresh address holds 5e18 shares, has no claim record.
2. `freshAddress` calls `market.claimWinnings()`.
   - `market.resolved == true`, `market.aborted == false`, outcome `1` wins, `disputed == false`.
   - `block.timestamp > resolvedTime + 1h publicNoticeDuration` (resolved Oct 2025).
   - `winnings = 5e18 * 39.58875e18 / 35.5e18 = 5.575880281690140845 USDT`.
   - `hasClaimed[fresh] = true`, shares are burned, 5.57588 USDT is transferred from the market.
3. The same 5 shares were already paid to `0x8eA7…` before the upgrade; this is a second payout for the
   same entitlement. Burning on the new claim prevents a third claim by that fresh address, but the
   duplicate entitlement has already been extracted. Splitting stale shares across fresh addresses lets
   the attacker extract the full duplicate payout (sum = proportional value of stale shares; one extra
   full entitlement).

## Before / after state (pinned block 141000539; `StaleClaim.t.sol`)

| Item | Before | After |
|---|---|---|
| `hasUserClaimed(0x8eA7…)` | true | true |
| `balanceOf(0x8eA7…,1)` | 5e18 | 0 (transferred) |
| `balanceOf(fresh,1)` | 0 | 5e18 → 0 (burned on claim) |
| `hasUserClaimed(fresh)` | false | true |
| `USDT.balanceOf(market)` | 18.247816901408450705 | 12.671936619718309860 |
| `USDT.balanceOf(fresh)` | 0 | 5.575880281690140845 |
| `winningPool` | 39.58875e18 | 39.58875e18 (fixed) |

Remaining valid unclaimed winnings in the market are **17.842816901408450705 USDT** (market balance minus
creator fee 0.405 USDT); after the 5.57588 USDT duplicate payment the market holds only 12.67194 USDT,
leaving a 5.57588 USDT shortfall for legitimate unclaimed winners (e.g. holder `0x5000…` has a 5.57588
USDT claimable that can no longer be fully paid if other winners claim first).

## Economics

- Attacker starts with stale shares whose purchase/claim cost is sunk (they were already paid once).
- PoC fork gas: 467,665 gas; on BSC at typical gas price this is << 0.01 USDT; payout is **+5.57588 USDT**.
- Net profit is positive and requires no flash loan, capital lockup, oracle or privileged role.
- Exposure is broader than market #41: **every market resolved before the upgrade at block 71685205**
  (Oct–Dec 2025; 296 resolved markets, 11 aborted markets in current set) where an address claimed
  under legacy implementation retains unburned shares; each such holder can repeat the payout once via
  a fresh address. Aborted markets had the same legacy non-burning `_claimRefund`; pre-upgrade refunders
  can likewise transfer stale shares and call `claimRefund()` again on the current implementation
  (current `claimRefund` burns shares; verified with synthetic state in `BehaviorProbe.t.sol` and
  analogous to the live winning-claim PoC).

## Preservation / limits of the proof

- The exploit requires holding stale shares from a claim executed under the pre-upgrade implementation
  (or receiving them after transferability was enabled). It is not achievable by an arbitrary address
  with no stale shares via a public mint; all 885 markets are existing. The concrete holder
  `0x8eA7…` is visible on-chain and unprivileged (EOA), and the fork test executes the exact
  transfer + claim sequence with no state overrides or pranks of privileged roles.
- The new implementation does burn shares on both `claimWinnings` and `claimRefund`, confirmed on fork
  (`BalanceProbe.t.sol`: post-claim/post-refund balance == 0; `totalSharesByOutcome` is intentionally not
  decremented, which keeps future per-share payouts correct and prevents further repeats after the
  stale shares are consumed).

## Fix direction

- Reconcile legacy claims before/with enabling transfers: snapshot addresses with `hasClaimed` under
  the legacy implementation and burn their stale outcome-token balances (or keep transfers disabled
  until done). At minimum, block transfers from addresses whose `hasClaimed` is true and prevent
  fresh-address claiming of those stale shares, and verify remaining `winningPool`/`effectivePool`
  solvency after cleanup. Because the upgrade is already live, a migration function should burn
  stale balances identified from pre-upgrade `WinningsClaimed` logs (and legacy refund events for
  aborted markets) or track claimed share supply to cap total cumulative payouts at `winningPool`.

## Included harness / reproduction

- `work/punk.coffee/fuzz/test/StaleClaim.t.sol` — pinned-block fork test (exact PASS output:
  `market USDT before 18247816901408450705`, `paid second time 5575880281690140845`,
  `market USDT after 12671936619718309860`).
- `work/punk.coffee/fuzz/test/BehaviorProbe.t.sol` — confirms new implementation burns shares on
  `claimWinnings` (winning id only) and `claimRefund` (all outcome ids), and leaves
  `totalSharesByOutcome` unchanged; confirms transfer-enabled behaviour.
- `work/punk.coffee/fuzz/test/DoubleClaim.t.sol` — earlier negative control showing the current
  implementation does burn shares and blocks simple claim→transfer→claim by the same fresh address
  (which is why the stale pre-upgrade holder is the required actor).
- Compile/run: `forge test --fork-url $BSC_RPC --fork-block-number 141000539 --match-contract StaleClaimTest -vvv`.
