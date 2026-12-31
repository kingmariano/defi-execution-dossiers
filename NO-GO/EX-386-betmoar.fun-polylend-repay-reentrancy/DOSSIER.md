# Betmoar.fun PolyLend — repay() ERC-1155 reentrancy drains other borrowers' collateral (EXTRACTABLE / HIGH; historical realized + conditional on new collateral)

- **Protocol:** Betmoar.fun (queue rank 2656, category Interface, track `services-tools`, wave 54 agent 4)
- **Chain:** Polygon (chain id 137)
- **Target contracts (PolyLend, all deployed by 0x5bc2c49a...)**: current deploy `0x5a7624fBd9Ee6baF806c0C01E90e52025fE9e4Df` (v5, `/lend` UI); `0x7c4f0540706b794da456dc49fc4e76517e2f1281` (v4); `0x4da214e6f0e53d44e6a08d29a67af0ce0b1f9b7d` (v3); `0xe69c6088516ca18094985fc7f15a0162a9ee9e34` (v2); `0xa08c06a875e25fe58dff61383be728324ce5554d` (v1, linked missing library)
- **Third-party dependencies:** Polymarket CTF `0x4D97DCd97eC945f40cF65F87097ACe5EA0476045`; WrappedCollateral WCOL `0x3a3bd7bb9528e159577f7c2e685cc81a765002e2` (6 dec, underlying USDC.e); USDC.e `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174`
- **Pinned blocks:** Polygon **99,883,945** (current-state checks); Polygon **96,278,686** (one block before the first realized attack at block 96,278,687; PoC fork)
- **Classification:** historically realized extraction (`$412` already stolen on-chain via this exact bug) and currently **conditional** on any new valuable collateral being deposited into repay-enabled v2–v5 contracts (current surviving collateral is either frozen v1 or resolved payout 0).
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_54/work/betmoar.fun/fuzz/test/BetmoarAudit.t.sol`
- **CI:** GitHub Actions run `52482255838` (7/7 tests PASS, including 1000-run fuzz); logs `work/betmoar.fun/ci-artifacts/run-52482255838/.../ci-run-poc2.log`.

## Bug

In PolyLend `repay(uint256 _loanId, uint256 _repayTimestamp)` (verified v5 source `es_5a76_PolyLend.sol` lines 308–341):
```
usdc.transferFrom(msg.sender, loans[_loanId].lender, amountOwed);            // L332
conditionalTokens.safeTransferFrom(address(this), msg.sender, ...);          // L334-336 → onERC1155Received(msg.sender)
loans[_loanId].borrower = address(0);                                          // L339 AFTER external call
```
- The borrower must be `msg.sender`; the attacker is a contract borrower.
- `offer()` accepts `_loanAmount = 0` (`balanceOf >= 0`, `allowance >= 0`, only rate bounds check at L181/L184), and `accept()` uses that 0 loan amount; the attacker is both borrower and lender.
- `repay()` transfers `amountOwed = 0` USDC (self-to-self) and then calls CTF `safeTransferFrom` to the borrower **before** zeroing `loans[_loanId].borrower`. The CTF invokes `onERC1155Received` on the attacker contract while the loan is still live. The callback calls `repay(loanId, block.timestamp)` again; every recursive frame transfers `collateralAmount` of `positionId` from the contract to the attacker and pulls 0 USDC. The callback wraps the call in `try/catch` so the terminal reverting frame unwinds cleanly. Result: `collateralAmount` is paid out repeatedly, draining **all CTF collateral of that position held for other active loans**, not just the attacker's own collateral.
- `acquire`: attacker splits `collateralAmount` WCOL into outcome tokens (CTF `splitPosition`, condition must be prepared; resolved conditions still split because CTF does not check `payoutDenominator`), uses the matching outcome (winning side for the largest historical theft; losing side for current v4 test).

## Realized on-chain exploitation (evidence)

1. **v5 `0x5a76` — 400 WCOL (≈$400) stolen from active loan 2 (position `0xf169...`, condition `0xc1a4830e...` Republican PA Senate Yes, CTF payout 1:0 per unit = $1)**:
   - Attacker contract `0xc898bb9ad0704c8c1c56871b0ec45a9981a035a7` (creator EOA `0xfd113e7c...`, block 96,278,382) executed 6 attack txs in blocks 96,278,687–96,279,133 (tx `0x01dc53d0...` at 96,278,687, `0x5307d341...`, `0x1438880a...`, `0x360789cb...`, `0xe8b5f953...`, `0x51b42636...`). Each tx requested/offered/accepted a 1,000,000-unit self-loan in f169, then emitted 69/69/67/67/65/56 `LoanRepaid` logs in one tx (nested reentrant frames) → 393M units transferred vs 6M deposited = **387M f169 net stolen**.
   - Late attacker contracts `0xf69c8cf8...` (deployed by `0x12e4582f...` block 98,364,386) and `0xd119d5f4...` (factory-created block 98,364,418) drained the remaining 13M f169 (loan 14 at block 98,364,412: 13M deposit, 2 `LoanRepaid` → 26M withdrawn). Total f169 drained = 400,000,000 raw = **400 WCOL = $400**.
2. **v4 `0x7c4f` — 12 WCOL (≈$12) stolen from active loans 0/1/2 (5M 72db Eigenlayer Yes + 7M 3011 Trump Yes, both payout 1)**:
   - Dec-2026 attack txs blocks 98,364,410–98,364,418 (`0xf69c`/`0xd119`): loan 14 (7M 3011) and loan 15 (5M 72db) each emitted two `LoanRepaid` logs in one tx, draining all 12M winning units; current CTF balance for those positions is 0 while loans 0/1/2 still show active obligations.
   - Total realized theft on 0x5a76 + 0x7c4f = **412 WCOL ≈ $412 USDC**; WCOL.unwrap pays USDC 1:1 (WCOL held 130,923,495 USDC at pinned block; CTF held 27.04e15 raw WCOL).

## Current state at pinned block 99,883,945 (verified in PoC `test_state_current_pinned_block...`)

| Contract | Active loan / obligation | CTF collateral balance | Value (condition payout) |
|---|---|---:|---:|
| `0x5a76` v5 (`/lend` UI) | loan2 400,000,000 f169 | **0** | $400 already stolen |
| `0x7c4f` v4 | loans 0 (5M 72db), 1 (5M 3011), 2 (2M 3011) | **0 / 0** | $12 already stolen |
| `0x7c4f` v4 | loan4 1,000,000 9912 (Kamala Yes) | 1,000,000 | **$0** (payout 0) |
| `0xe69c` v2 | loan2 5,000,000 b872 (Keycat Yes) | 5,000,000 | **$0** (payout 0) |
| `0x4da2` v3 | loan5 5,000,000 b872 | 5,000,000 | **$0** (payout 0) |
| `0xa08c` v1 | loan0 10,000,000 72db (Eigenlayer Yes) | 10,000,000 | $10 **frozen**: `repay()` links InterestLib `0xd9145CCE52D386f254917e481eB44e9943F39138` with no code (0 nonce); compiler `delegatecall to non-contract` reverts every repay |

- All 5 contracts hold **0 USDC and 0 native**.
- The reentrancy path is still live on v2–v5 at the pinned block: `test_current_7c4f_reentrancy_reachable_but_zero_value` drains the 1M losing 9912 units from `0x7c4f` (nested repay fires) but returns $0 profit because 9912 pays 0. Any new valuable collateral deposited into v2–v5 (the `/lend` app is live) becomes immediately drainable by the same attack, including a new lender's or borrower's collateral of the same positionId as any active loan.

## PoC reproduction (CI run 52482255838, `github-actions`)

```
cd fuzz && forge test -vv
```
- `test_state_pre_attack_block_has_400usd_victim_collateral()` — PASS: block 96,278,686, loan2 holds 400M f169.
- `test_exploit_reentrancy_drains_5a76_400_usd()` — PASS: attacker splits 40 WCOL (40M raw) to f169, self-loans 0 USDC, nested repay drains **400M victim + own 40M = 440M f169**; after redeem [1,2] and WCOL.unwrap, receives **440,000,000 USDC raw = 440 USDC**, net **+400 USDC** over 40 USDC capital; 10 nested successful repays (11 transfers).
- `testFuzz_reentrancy_drain_amount(uint256)` — PASS **1000 runs** (C ∈ [40M, 80M]): victim loses collateral, USDC gained = own capital + victim loss, net positive.
- `test_control_no_reentrancy_no_profit()` — PASS: same flow with callback disabled, victim balance unchanged, attacker receives only own 40 WCOL.
- `test_state_current_pinned_block_after_realized_exploits()` — PASS (table above).
- `test_current_a08c_repay_bricked_missing_library()` — PASS: pranked borrower repay reverts; 10 WCOL stays frozen.
- `test_current_7c4f_reentrancy_reachable_but_zero_value()` — PASS: live nested repay drains 9912 but payout 0 → no USD profit.
- Only model change: `vm.store` supplies temporary WCOL balance (slot 3) for the attacker's split collateral; all PolyLend/CTF interactions run on deployed bytecode at the pinned/historical fork.

## Economics

- Historical realized: **$400 (0x5a76) + $12 (0x7c4f) = $412 USDC** at par (f169/72db/3011 all resolved payout 1 WCOL; WCOL unwrap 1:1 USDC).
- PoC modeled capital 40 WCOL (~$40) returned plus +$400; Polygon gas ~1.93M gas ≈ $0.02–0.05 at low gas; no flash loan needed for the 40-WCOL path. Real attackers also used Balancer flash loans/NegRisk exchange operations (`0xf69c`/`0xd119` contracts).
- Current immediate positive-USD extraction = **$0** (v1 frozen $10; all repay-enabled residual collateral resolves to 0); realization requires a future collateral deposit into a v2–v5 active position (or a winning outcome token). Hence folder `conditional` despite realized historical extraction.

## Fix

Move `loans[_loanId].borrower = address(0)` (and a settled flag) before the CTF `safeTransferFrom` in `repay()` (CEI), add `nonReentrant` to `repay`, and reject `offer(... _loanAmount == 0)`; apply CEI in `accept`, `reclaim`, `transfer`; migrate/disable v1 and legacy deployments; ensure the linked library is deployed or remove the library link for v1.
