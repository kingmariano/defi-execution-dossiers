# Musical Chairs — stale `stakeAmount` over-refund in `requestRefund`

- **Protocol:** Musical Chairs (MusicalChairsGameV5)
- **Chain:** Arbitrum (chain id 42161); game also deployed on Ethereum and Base (zero value at pin)
- **Pinned block:** 536111000
- **Verdict:** EXTRACTABLE — confidence MEDIUM (deterministic fork PoC; extraction belongs to the specific registered depositor of game 115, acknowledges no arbitrary attacker path)
- **Proxy:** `0xEDA164585a5FF8c53c48907bD102A1B593bd17eF`
- **Implementation:** `0xF19893332D51481733DEd86363b0e9e9070a2A55B` (MusicalChairsGameV5)
- **Affected depositor:** `0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca` (Arbitrum game 115)
- **Affected game:** game id `115`, state `Cancelled`, created block 451,828,441, deposit `0.0007 ETH` in tx `0xf660d9c64ab6c51f5e7b044572f7f56af5df46efd1f1e94e8748d727d8af8f4e` block 451828477 (GameDeposit(115, 0xFb08..., 700000000000000)), cancelled tx `0xe4d1fac68b15b9d47b121dc6cf839b75145bd135dcdb032a4021a9544b04209f` block 451829168 in the `stakeAmount = 0.0007 ETH` era.

## Bug

`MusicalChairsGameV1/V2/V3/V4/V5` stores a single global `stakeAmount` and does not snapshot the stake per game or per deposit. `requestRefund(gameId)` (and `permissionlessTimeoutRefund(gameId)`) pays the **current** `stakeAmount`:

```
(bool sent, ) = msg.sender.call{value: stakeAmount}("");
```

`stakeAmount` was changed four times on Arbitrum:
- `0.05 ETH` -> `0.025 ETH` (block 369,320,523)
- `0.025 ETH` -> `0.002 ETH` (block 386,454,320)
- `0.002 ETH` -> `0.0007 ETH` (block 420,906,724)
- `0.0007 ETH` -> `0.0022 ETH` (block 460,974,504)  ← current value at pin

Game 115 was created and deposited while `stakeAmount` was `0.0007 ETH`; it was cancelled in the same era. When its depositor calls `requestRefund(115)` now, the contract pays the current `0.0022 ETH`, overpaying by `0.0015 ETH` from other games' funds / accumulated balances. The same stale-variable pattern also affects `permissionlessTimeoutRefund` (any older waiting game with lower-stake deposits) and `recordResults` (backend-only pot math), but the live, callable instance is game 115's depositor via `requestRefund`.

Why no check catches it: `requestRefund` checks only `game.state` is `Cancelled/Failed`, `refundClaimed[gameId][msg.sender] == false`, and `depositedPlayers[msg.sender] == true`. There is no per-deposit stake or per-game stake snapshot to compare against. `game.depositCount` is decremented after the refund, but the ETH amount is the global `stakeAmount`.

## Path

1. Owner changed global `stakeAmount` from `0.0007 ETH` to `0.0022 ETH` at block 460,974,504.
2. `0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca` (registered depositor of cancelled game 115; `getPlayerDepositStatus(115, 0xFb08...) == true`, `refundClaimed(115, 0xFb08...) == false`) calls `requestRefund(115)`.
3. Contract sets `depositedPlayers[msg.sender] = false`, `refundClaimed[gameId][msg.sender] = true`, decrements `game.depositCount`, and sends `stakeAmount = 2,200,000,000,000,000 wei` (0.0022 ETH) to the caller. The caller deposited only 0.0007 ETH, so 0.0015 ETH comes from other players'/contract funds.

The caller must be the registered depositor address; an arbitrary attacker cannot pass `depositedPlayers` (verified in the same PoC: `requestRefund(115)` from `0x...A11CE` reverts `NoDepositFoundForRefund`, `permissionlessTimeoutRefund(115)` reverts `GameAlreadyEnded`, `claimWinnings(97)` reverts `NotAWinner`, `depositStake(33)` reverts `NotRegisteredPlayer`). This address is an unprivileged game player (not owner `0xd0fe...` or backend `0x85a6...`), so the over-refund is an unprivileged external extraction available to that existing depositor. The account has EIP-7702 delegation code (`0xef0100...63c0c19a282a1b52b07dd5a65b58948a07dae32b`), and control follows the account's delegated wallet ownership.

## Before / after state (block 536111000)

Before:
- `stakeAmount()` = `2,200,000,000,000,000` wei (0.0022 ETH)
- `getGameInfo(115)`: id 115, state `Cancelled` (enum 2), depositCount 1, ended block 451,829,168
- `getPlayerDepositStatus(115, 0xFb08...)` = true
- `refundClaimed(115, 0xFb08...)` = false
- Historical deposit: `GameDeposit(115, 0xFb08..., 700,000,000,000,000)` = 0.0007 ETH
- Contract balance: `5,379,833,333,333,336` wei (0.005379833 ETH); `accumulatedCommission` = 0.000756 ETH

After `requestRefund(115)` from `0xFb08...`:
- Depositor balance: `+2,200,000,000,000,000` wei (0.0022 ETH)
- `getPlayerDepositStatus(115, 0xFb08...)` = false
- `refundClaimed(115, 0xFb08...)` = true
- `game.depositCount` for 115 = 0
- Contract balance: `5,377,633,333,333,336` wei (minus 0.0022 ETH)
- Net extraction above the 0.0007 ETH deposited: **+0.0015 ETH**

## Economics

- Gross over-refund: `0.0022 - 0.0007 = 0.0015 ETH`.
- At ETH $1,519.03 (DefiLlama/CoinGecko at pin) => **+$2.28**.
- Gas measured: 181,371 gas for `test_staleStakeOverRefund_game115`; at 0.02 gwei/gas on Arbitrum and ETH $1519 => `181,371 * 0.02e-9 * 1519 ≈ $0.0055`.
- No flash loan, bridging, or slippage (native ETH refund; the attack is a single `requestRefund` call). **Net ≈ $2.27** for the depositor; capital is historical (already locked in game 115).
- The contract is already short of its nominal unclaimed-winner liabilities: event reconciliation at pin shows unclaimed winnings in games 97 (0.004 ETH), 116 (0.0010185 ETH), 120 (0.00090533 ETH) = ~0.0059238 ETH against a balance of 0.0053798 ETH, plus game 115's refund; an owner `executeEmergencyWithdrawal()` at block 452,374,570 (tx `0xa82e8d8dac62c96ca3fad8a33e55bbf3c6d12b690a85cef8e06249aeb6e720ae`, 0.004 ETH to owner) removed funds earlier. Thus the over-refund is a first-come claim on already-insolvent accounting; if other claims drain the balance first, the 0.0022 ETH transfer can revert for insufficient balance.

## PoC path

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_25/work/musical-chairs/fuzz/test/MusicalChairsRefund.t.sol`
- Evidence log: `research/campaigns/remaining-defi-categories/waves/wave_25/work/musical-chairs/evidence/musical-chairs-poc.log`
- Results:
  - `[PASS] test_staleStakeOverRefund_game115()` — logs `currentStake: 2200000000000000`, `historicalStake: 700000000000000`, `depositor refund received: 2200000000000000`, `net extraction above deposit: 1500000000000000`, `contract balance before: 5379833333333336`
  - `[PASS] test_arbitraryAttacker_cannotRefundOrClaim()` — confirms arbitrary `0xA11CE` cannot call refund/claim/deposit; all revert.
  - `[PASS] test_initializeV5CallableButHarmless()` — `initializeV5()` is callable by anyone at pin (version 4) but empty body; balance unchanged.

## Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_25/work/musical-chairs/fuzz
FORK_URL=https://arb1.arbitrum.io/rpc forge test -vv
```

The PoC forks Arbitrum at block 536111000, reads game 115 state, pranks the historically registered depositor `0xFb08...`, calls `requestRefund(115)` on the deployed proxy, and asserts the 0.0022 ETH payout vs the 0.0007 ETH event deposit.

## Risks / caveats

- **Actor restriction:** only the registered depositor `0xFb08...` of game 115 can trigger the over-refund; the bug is not callable by an arbitrary address (verified). The finding is promoted as an unprivileged existing-player extraction, not a permissionless anyone-can-drain bug.
- **Insolvency / race:** contract balance (0.0053798 ETH) is already less than nominal unclaimed winnings (~0.0059238 ETH) plus game 115; if other claimants act first or owner withdraws remaining commission, `requestRefund(115)` may fail with insufficient balance (its low-level `msg.sender.call{value: stakeAmount}` returns false and reverts `ETHRefundFailed`).
- `recordResults` also uses current `stakeAmount` for pot calculation and `permissionlessTimeoutRefund` uses it for timeout refunds; these are secondary instances. Backend-triggered `recordResults` is privileged; only game 115 is live for public extraction today.
- The 0.004 ETH owner emergency withdrawal (`executeEmergencyWithdrawal`) and 7-day timelock / ownership mechanisms are privileged and were not counted as unprivileged extraction.
- `initializeV5()` is publicly callable because the proxy initialized version is 4, but its body is empty (only sets version to 5); calling it is harmless and only front-runs an empty initializer.
