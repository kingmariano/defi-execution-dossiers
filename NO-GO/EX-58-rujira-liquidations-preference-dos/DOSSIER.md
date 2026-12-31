# Rujira Liquidations — borrower preference `Repay` message permanently blocks permissionless liquidation (bad-debt DoS)

**Verdict:** EXTRACTABLE (liquidation DoS / bad-debt shift; conditional on the borrower's account reaching the liquidation threshold)
**Confidence:** HIGH
**Campaign:** remaining-defi-categories, Wave 12, agent 18 (queue rank 585)
**Chain:** THORChain (CosmWasm), pinned height `29195820`
**Primary contract:** `rujira-ghost-credit` `thor1ekkt8wfls055t7f7yznj07j0s4mtndkq546swutzv2de7sfcxptq27duyt` (code_id 211, wasm sha256 `aeeee4ce87c3ff1f28cafc8106037f461076a8043024757db59a41cd80611d14`, contract version 1.0.5)

> No EX number assigned here; the parent assigns this campaign's EX IDs from EX-01.

## Protocol and addresses

Rujira Liquidations is the liquidation surface of Rujira on THORChain: `rujira-fin` oracle-priced tracking orders and the `ghost-credit` / `ghost-vault` / `rujira-account` credit and liquidation engine. All deployments were enumerated from the THORChain `/thorchain/contracts` registry and the ghost-credit account index at height `29195820` (see `addresses/rujira-liquidations.json`, 605 deployment rows):

- `rujira-ghost-credit` registry (code_id 211, version 1.0.5, source commit `8a15301`): `thor1ekkt8wfls055t7f7yznj07j0s4mtndkq546swutzv2de7sfcxptq27duyt`
- 30 `rujira-ghost-vault` lending pools (code_id 216, version 1.2.0): e.g. `thor1qytpj4gxl75n0flt54mxl3r3z7ayxv0vhnctx7pk9ea2sljafvrqsrhwrg` (sol-sol), `thor1pkuuapnanzxseywxgp2dmd39p2ysgws2gq9dzs2kw680ed7x58rq03fs9a` (eth-dai), plus eth-usdc / btc / rune / etc. vaults (deposit pools and debt obligations recorded at pinned height in `work/rujira-liquidations/evidence/rujira_state_29195820.json`)
- 505 `rujira-account` credit accounts (code_id 69, version 0.0.0): all are instantiate2 children created by ghost-credit (`creator=admin=ghost-credit`, all 505 appear in `ghost-credit all_accounts`, `creator=admin=ghost-credit`)
- 69 `rujira-fin` markets (code_id 220, version 3.0.3, source commit `7926a6c`): 68 scanned at pinned height + 1 helper-excluded market `thor1ar3grsxufvmr3fq8j92ssvc8vcyzdkhh9rlg5mdmuw8we552htxsf4mct2` (cbbtc/btc) — 78 oracle-priced tracking orders across 12 markets, 648 non-oracle orders excluded by the adapter
- Admin/code-uploader: `thor1hmfsqvr4cyh02z6le3wej0v4y7l605zlxjw022` (CodeInfo.creator for code_ids 69/211/216/220; ContractInfo.admin of core contracts); original contract creator: `thor1e0lmk5juawc46jwjwd0xfz587njej7ay5fh6cd`

On-chain wasm hashes at height `29195820` match the exact source commits in `artifacts/checksums.txt`: code 211 `aeeee4ce…` = commit `8a15301` (ghost-credit v1.0.5); code 216 `e1d03e99…` = `ad8e7bb`/`814888f` (ghost-vault v1.2.0); code 220 `878453a0…` = `7926a6c` (FIN v3.0.3); code 69 `88f40039…` = `2adfa13`/`1736222` (rujira-account 0.0.0).

## Bug

`ExecuteMsg::Account` → `AccountMsg::SetPreferenceMsgs(Vec<LiquidateMsg>)` is owner-only but stores attacker/borrower-supplied liquidation preference messages **without validation** (`contracts/rujira-ghost-credit/src/contract.rs:357-364`; `account.rs:236-237`). Up to 10 messages are accepted, including `LiquidateMsg::Repay(denom)` with an arbitrary denom string.

When any unprivileged liquidator calls `ExecuteMsg::Liquidate { addr, msgs }`, ghost-credit builds a queue of solver messages followed by the account's preference messages (preferences are popped first; `contract.rs:76-99`). `DoLiquidate` calls `execute_liquidate` before emitting a submessage. For a preference `Repay(denom)`, `execute_liquidate` performs synchronous validation:

- `BORROW.load(deps.storage, denom)` returns `StdError::NotFound` when `denom` is not a registered vault debt denom;
- `query_balance(account, denom)` returning zero returns `ContractError::ZeroDebtTokens` (`contract.rs:376-382`);
- a zero-debt/no-vault/other synchronous error also returns before a submessage is created.

`DoLiquidate` only skips `ContractError::InvalidCollateral` for preference steps:

```rust
Err(err @ ContractError::InvalidCollateral { .. }) if is_preference => {
    Response::default().add_event(event_execute_liquidate_preference_error(err.to_string()))
}
Err(err) => return Err(err),
```

(`contract.rs:139-170`). Any other synchronous error from a preference message propagates and reverts the entire `Liquidate` transaction, so the liquidator's messages never execute. The existing `reply()` handler only ignores errors from **submessages** (`REPLY_ID_PREFERENCE`, `contract.rs:510-518`); it never sees synchronous validation errors. This semantic gap is exactly the bug: the code intends preference messages to be best-effort (it even has a test `invalid_preference_does_not_block_liquidation` for an `Execute` preference with invalid collateral), but `Repay` preference errors are returned synchronously and are not skipped.

A liquidator cannot bypass or outrun preferences: preferences are appended after solver messages and popped first, and `DoLiquidate` requires `info.sender == ghost-credit`. The account owner can set the preference while the account is still safe (adjusted LTV < 0.9), and once the account reaches the liquidation threshold (`adjusted_ltv >= liquidation_threshold = 1`), every liquidation attempt reverts. The owner can even set multiple preferences or switch denoms; the same bad preference persists until the owner removes it (owner-only `SetPreferenceMsgs`).

## Path

1. Borrower creates a credit account via ghost-credit `ExecuteMsg::Create { salt, label, tag }` (or already owns one).
2. Borrower deposits collateral and borrows via `AccountMsg::Borrow(coin)`; debt is recorded in the relevant ghost-vault delegate and the borrowed tokens are sent to the credit account.
3. Borrower moves the borrowed tokens out via `AccountMsg::Send { to_address: owner, funds }` (or `Execute`/swap), leaving zero balance of the debt denom in the credit account.
4. Borrower calls `ExecuteMsg::Account { addr, msgs: [AccountMsg::SetPreferenceMsgs([LiquidateMsg::Repay(debt_denom)])] }` (or uses an unknown denom string). Owner-only check passes; no validation of the message.
5. Collateral price declines / interest accrues until `adjusted_ltv >= 1` (liquidation threshold). For a max-LTV account (adjusted threshold 0.9), a ~10% collateral decline moves raw LTV from ~63% to ~70% and adjusted LTV from 0.9 to 1.0; the 23 accounts already at `ltv >= 1` at the pinned height show this is an ordinary live state.
6. Any liquidator calls `ExecuteMsg::Liquidate { addr, msgs: [swap, Repay, ...] }`. `DoLiquidate` pops the borrower preference first and executes `Repay(debt_denom)`. With zero balance in the account it returns `ZeroDebtTokens`; with unknown denom it returns `NotFound`. `DoLiquidate` returns the error (`Err(err) => return Err(err)`), reverting the entire liquidation.
7. Liquidation is permanently blocked while the preference is set. The account owner keeps the borrowed funds and the collateral remains locked/unseizable. If collateral value falls below the debt (non-recourse), the borrower abandons the account and ghost-vault lenders absorb the shortfall; even before raw undercollateralization, liquidation is frozen and lenders cannot recover through the normal liquidation path.

## Pinned-state proof / before-after state

- Pinned THORChain height `29195820`: ghost-credit config `collateral_ratios` 14 denoms (13 at 0.7, gaia-atom 0), `liquidation_threshold = 1`, `adjustment_threshold = 0.9`, `liquidation_max_slip = 0.3`, `fee_liquidation = 0.01`, `fee_liquidator = 0.005`, `full_liquidation_threshold = 500000`; 14 borrow vault denoms registered in `BORROW`.
- 505 credit accounts total; 181 non-empty; 23 with `ltv >= 1` (liquidatable at pinned height); **0 accounts currently have liquidation preferences set** (so no live account is currently exploiting the DoS). Aggregate oracle-valued debt `38,984,258,244,312.586` and full collateral `77,933,496,527,991.22` in 8-dp USD value fields (≈ $389,842.58 debt vs $779,334.97 collateral); the 23 liquidatable accounts hold ≈ $7,478.33 debt and ≈ $8,849.46 full collateral; 2 accounts are already raw-underwater (`debt > full collateral`) with ≈ $0.21 aggregate shortfall. The live state confirms the liquidation path is active and that accounts routinely cross `adjusted_ltv >= 1`.
- PoC (`work/rujira-liquidations/fuzz/liquidation_with_audit_tests.rs`, patch `preference_dos.patch`) runs against exact deployed source commit `8a15301` in `cw-multi-test`:
  - `audit_preference_repay_zero_balance_blocks_liquidation`: sets preference `[Repay(USDC)]` with zero USDC balance in the credit account; `ctx.make_unsafe()` sets LTV > 1; a normal liquidation with solver swap ETH→USDC + Repay returns error containing `ZeroDebtTokens`, and `ctx.state()` is identical before/after (account remains unsafe, LTV > 1).
  - `audit_preference_repay_unknown_denom_blocks_liquidation`: sets preference `[Repay("not-a-vault-denom")]`; same liquidation reverts with `not found`/`NotFound`; state unchanged.
  - Control: without malicious preferences the same swap+repay sequence succeeds and leaves the account safe (upstream tests `liquidation_preference_order`, `valid_preferences_can_complete_liquidation_without_solver_messages`, and `repayment_rounding_uses_the_minimum_integer_budget` pass on the same code).
- Full test result: `cargo test -p rujira-ghost-credit --lib` — **24 passed, 0 failed** (22 upstream + 2 audit PoC; `fuzz/full_suite.log`; slow boundary test 89.79s `fuzz/upstream_slow_test.log`). On-chain code hash equivalence: `aeeee4ce…` at height `29195820` == `artifacts/checksums.txt` at commit `8a15301`; tested source equals deployed source.

## Economics

- Attacker is an unprivileged credit-account owner. Capital required is the collateral needed to open/borrow; attacker borrows up to the adjustment threshold (`adjusted_ltv < 0.9`; raw LTV up to ~63% for 0.7 collateral ratios), sends borrowed tokens to an external address, and sets `Repay(debt_denom)` as preference.
- Trigger: collateral price decline (or interest accrual) that moves the account to `adjusted_ltv >= 1` (raw LTV ~70% at threshold; ~10% drop from max-LTV position). This is ordinary market movement in a live lending market with 23 accounts already past the threshold; no oracle manipulation is required (collateral pricing is THORChain-native enshrined oracle).
- Result: normal liquidation would sell collateral at ~1.43x debt coverage, repay debt + 1%/0.5% fees, and return remaining collateral/equity to the borrower. With the preference DoS, every liquidation reverts, so the borrower keeps the borrowed funds and the collateral stays locked. If the collateral value subsequently falls below the debt (non-recourse account), the borrower keeps the borrowed principal and abandons the account; ghost-vault depositors absorb the shortfall. Borrower net gain equals the debt shortfall/lost recovery versus the normal liquidation path; lender loss is the same shortfall. Attacker also denies protocol/liquidator fees (1% + 0.5%) on those accounts.
- Cost: normal transaction fees for account creation, borrow/send, and `SetPreferenceMsgs`; no flash loan or privileged role. Break-even is any account that reaches the liquidation threshold and would otherwise be liquidated with a shortfall (or simply wants to freeze liquidation); for lenders the exposure is the aggregate ghost-credit debt at risk (≈$389.8k pinned-block oracle value, of which 23 liquidatable accounts already hold ≈$7.5k debt).
- Gate: conditional on the borrower's account reaching `adjusted_ltv >= 1` after the preference is set (collateral drop ~10% from max safety or interest accrual). No live account currently has preferences set (0/505); the vulnerability is available to any newly created or existing account immediately.

## PoC / reproduction

- Patch: `research/campaigns/remaining-defi-categories/waves/wave_12/work/rujira-liquidations/fuzz/preference_dos.patch`
- Full test file with audit tests: `.../work/rujira-liquidations/fuzz/liquidation_with_audit_tests.rs`
- Logs: `.../work/rujira-liquidations/fuzz/poc_tests.log` (2 passed), `full_suite.log` (24 passed), `upstream_slow_test.log` (24-test suite slow case 89.79s).
- Reproduction:
  1. Clone `thorchain/rujira`, check out commit `8a15301` (`contracts/rujira-ghost-credit` version 1.0.5).
  2. Apply `preference_dos.patch` under `contracts/rujira-ghost-credit/src/tests/liquidation.rs` (or copy `liquidation_with_audit_tests.rs` over it).
  3. `CARGO_TARGET_DIR=/tmp/opencode/rj8a-target CARGO_BUILD_JOBS=2 cargo test -p rujira-ghost-credit --lib audit_preference -- --nocapture` → 2 passed; full suite `--lib` → 24 passed.
  4. Source equivalence to deployed state: query THORChain ABCI `/cosmwasm.wasm.v1.Query/Code` for code_id 211 at height `29195820`: sha256 `aeeee4ce87c3ff1f28cafc8106037f461076a8043024757db59a41cd80611d14`; matches `git show 8a15301:artifacts/checksums.txt` `rujira_ghost_credit.wasm`.

## Risks / caveats

- This is a permissionless liveness/DoS bug whose positive-net benefit to the borrower materializes when the account reaches the liquidation threshold and collateral value falls short of debt; before raw undercollateralization the loss is the lost liquidation opportunity/fees and frozen recovery, not immediate principal theft. Under the campaign rule that positive-net conditional extraction qualifies, it is EXTRACTABLE; if only immediately executable, already-insolvent theft counts, this would be a conditional/high-severity denial-of-liquidation finding rather than immediate theft. It is not a soft negative: the path is deterministic, PoC-confirmed, and source-equivalent to deployed code; 23 live accounts already meet the liquidation threshold.
- No on-chain account currently has liquidation preferences set (0/505 at height `29195820`), so the pinned state is pre-exploit but has live liquidatable accounts and active ghost-vault debt pools; no assumption of a compromised admin is needed.
- The first PoC uses a preference `[Repay(debt_denom)]` with zero debt-denom balance; an attacker can always achieve zero balance by sending borrowed funds out via `AccountMsg::Send`, or use an unregistered denom string (`LiquidateMsg::Repay("not-a-vault-denom")`) which requires no balance at all.
- Owner-only `SetPreferenceMsgs` is not a mitigation: the account owner is the attacker/borrower and is unprivileged relative to the protocol; only an admin chain sudo/contract migration could clear or validate preferences for all accounts (admin is `thor1hmf…`). Admin/privileged paths were not used for exploitability.
- Secondary notes recorded in `waves/wave_12/results/rujira-liquidations.json`: 78 oracle-priced FIN tracking orders across 12 markets hold ~$14k-class escrow in enshrined-oracle prices; FIN oracle price read has no explicit staleness timestamp (enshrined chain-native oracle, not attacker-manipulable); 23 liquidatable ghost-credit accounts; 0 preferences currently set; no other unprivileged extraction path found.
