# Bepro Network — NetworkV2 cancelBounty + updateBountyAmount stale-tokenAmount drain (EXTRACTABLE / HIGH)

- **Protocol:** Bepro Network (queue rank 2655, category Services, track `services-tools`, wave 54 agent 4)
- **Chain:** Moonbeam (chain id 1284)
- **Primary address (live, loss-bearing):** `0xa9938c8712552Fe0b5312547fA96Ad9f14d58d3C` — NetworkV2 (current active set 6)
- **Supporting addresses:** BEPRO token `0x4edf8e0778967012D46968ceadb75436d0426f88`; NetworkRegistry `0x34DD5F63437FdC20557a8C6dDAeA056d3661c5e0`; treasury EOA `0x1260E3ca7aD848498e3D6446FBcBc7c7A0717607`
- **Pinned block:** Moonbeam **16,796,699**
- **Classification:** `executable_now` — permissionless, no role/timing/victim; capital-only gate (~2,382,592 BEPRO ≈ $61, returned + profit in same tx)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_54/work/bepro-network/fuzz/test/BeproAudit.t.sol`
- **CI:** GitHub Actions run `52481273711` (`work/bepro-network/ci-artifacts/run-52481273711/.../ci-run-poc.log`), 4/4 tests PASS, including 1000-run fuzz.

## Bug (state inconsistency)

`NetworkV2.cancelBounty()` (source line 432 → `_cancelBounty` line 160) marks `bounty.canceled = true`, pays 99% of `bounty.tokenAmount` back to the creator (1% registry cancel fee to treasury), and **does not clear `bounty.tokenAmount`**.

`NetworkV2.updateBountyAmount(id, newTokenAmount)` (line 467) checks only:
- `_isBountyOwner(id)` — caller is creator;
- `_isInDraft(id, true)` — within `draftTime` (86,400 s from `creationDate`), always true in the same tx/block;
- `_isFundingRequest(id, false)` — `fundingAmount == 0`, true for a normal bounty; and
- `newTokenAmount > 0 && newTokenAmount != bounty.tokenAmount`.

It **never checks `canceled`, `closed`, or `_isNotCanceled(id)`**. After `cancelBounty` returns the creator's deposit, lowering the stale `tokenAmount` transfers `tokenAmount - newTokenAmount` from the contract's general BEPRO balance to the creator. That balance contains the oracle stake pool (`totalNetworkToken` = 2,362,481.733 BEPRO) plus other bounties' escrow. The same missing status check also exists in `cancelFundRequest`/`hardCancel`/`closeBounty` interactions (secondary), but the cancel→update path needs no Council or privilege.

## Exploit path (single transaction, pinned block)

Deployed state at block 16,796,699:
- B0 = `token.balanceOf(NetworkV2)` = **2,382,591.733174064684127764 BEPRO**
- `totalNetworkToken()` = `oraclesDistributed()` = 2,362,481.733174064684127764 BEPRO (oracle stakes)
- Registry locked = 1,007,602.748333 BEPRO; `bountyIndex` = 16 (13 closed, 0 canceled), `draftTime` = 86,400 s, registry `cancelFeePercentage` = 1,000,000 (1%), `closeFeePercentage` = 10,000,000 (10%)
- Only allowed transactional/reward token = BEPRO (len 1 each).

1. Attacker contract/EOA holds N = B0 + 1 wei BEPRO (2,382,591.733174064684127765 BEPRO; market value ≈ $61.20 at $0.0000256869/BEPRO; capital returned in step 5).
2. `BEPRO.approve(NetworkV2, max)`.
3. `openBounty(N, BEPRO, address(0), 0, 0, ...)` — id 17; contract balance becomes B0+N; `bounty.tokenAmount = N`, `fundingAmount = 0`, `canceled = false`.
4. `cancelBounty(17)` — allowed in draft; sets `canceled = true`; transfers `fee = N/100` (23,825.917331740646841277 BEPRO) to treasury and `N - fee` (2,358,765.815842324037286488 BEPRO) to attacker; contract balance returns to B0; **storage `tokenAmount` still N**.
5. `updateBountyAmount(17, 1)` — still in draft, fundingAmount 0, new(1) < stored N ⇒ `retrieveAmount = N - 1 = B0`; `BEPRO.transfer(attacker, B0)` succeeds from oracle/bounty balance; NetworkV2 BEPRO balance becomes **0**.
6. Attacker final = (N − fee) + (N − 1); net profit = **N − fee − 1 = 2,358,765.815842324037286487 BEPRO**.

## Before / after state

| Item | Before | After |
|---|---:|---:|
| NetworkV2 BEPRO balance | 2,382,591.733174064684127764 | **0** |
| `totalNetworkToken` (oracle liabilities) | 2,362,481.733174064684127764 | unchanged 2,362,481.733... (insolvent) |
| `bounties[16].tokenAmount` | 0 / index 16 | index 17 created N, then 1 |
| Attacker BEPRO before tx | N (temporary capital) | 0 → (N−fee) → (N−fee)+(N−1) |
| Treasury BEPRO fee | — | +23,825.917331740646841277 |
| Attacker net BEPRO | 0 | **+2,358,765.815842324037286487** |
| Protocol loss (BEPRO) | — | **−2,382,591.733174064684127764** |

## Economics

- DefiLlama/CoinGecko BEPRO price at 2026-12-29: **$0.00002568692731220333**; Uniswap (Ethereum) Dexscreener price $0.00002636.
- Gross profit ≈ **2,358,765.815842 BEPRO × $0.000025686927 = $60.59** (at $0.00002636 → **$62.18**), before gas.
- Capital: temporarily hold 2,382,591.733 BEPRO (~$61.20) for one transaction; capital is recovered in step 4 and step 5; net ≈ $60.59 minus Moonbeam gas (<$0.01).
- Gate: **capital only** — no role, victim, wait, oracle, or off-chain actor. The BEPRO is available via the Ethereum BEPRO market (~$18.8k DEX liquidity at $0.000026, buying ~2.38M BEPRO is ~$61 notional) and the Moonbeam bridged BEPRO token's third-party bridge minter role (`0x766E...` proxy, mapped in `addresses/bepro-network.json`); OTC holders are an alternative. Sourcing is the only practical constraint and is a capital/bridging gate, not an authorization gate.
- **Recovery/falsifier:** if NetworkV2 BEPRO balance were 0 or `updateBountyAmount` reverted on canceled bounties, no theft; at pinned state the test executes and drains all BEPRO.

## PoC tests (deployed code, pinned fork)

Run in GitHub Actions CI (`machine: github-actions`, run `52481273711`):
```
cd fuzz && forge test -vv
```
- `test_state_reconciled_at_pinned_block()` — PASS (block 16796699; governor, params, balances, bounties).
- `test_exploit_cancel_then_update_drains_networkv2()` — PASS; asserts attacker profit = N−fee−1 and NetworkV2 balance == 0.
- `testFuzz_update_after_cancel_profit(uint256)` — PASS **1000 runs**; bounds N ∈ [1e18, B0], asserts Net > capital and contract loss = N−1.
- `test_control_update_without_cancel_no_gain()` — PASS (negative/positive-control: without cancel, update only returns own deposit −1 wei; no profit).

Only model change: `vm.store` supplies the temporary BEPRO balance at attacker's slot (storage mapping slot 2) for initial capital; all exploit calls/state checks execute against the unmodified deployed NetworkV2 at pinned block.

## Risks / related findings

- Contract becomes insolvent: all oracle-locked BEPRO and bounty escrow can be withdrawn by the attacker; oracles cannot `manageOracles(false, ...)` after the drain.
- Related missing status guards in NetworkV2: `updateBountyAmount` lacks `_isNotCanceled`/`_isOpen`; `closeBounty` lacks `bounty.funded` for funding requests and `cancelFundRequest` lacks closed/draft check (requires a Council proposer to close underfunded requests, then owner can double-refund contributions; same root cause class). `hardCancel` is governor-only.
- Moonriver v1 Network `0x85dE...` holds 49,017,003.6 BEPRO (~$1,259) but the analogous merge/update mismatch (`proposeIssueMerge` then `updateIssue` lowers `tokensStaked` before `closeIssue` pays stale PR amounts) requires `getOraclesByAddress(msg.sender) >= 25,000,000 BEPRO` (COUNCIL_AMOUNT); circulating Moonriver supply outside the contract is ~26M, so it is capital/liquidity-gated and not currently a clean extraction (documented, not claimed as EX).
- Legacy Moonbeam sets 1/2/3/5 registries hold 99.99 BEPRO each locked to governor `0x8c2f6031...`; not attacker-unlockable. Set 4 zero. Moonbeam BEPRO token roles: admin/minter mapped; third-party bridge minter not audited (trust boundary).

## Fix

Add `_isNotCanceled(id)` (and `_isOpen(id)` where relevant) to `updateBountyAmount`, and clear/reset `bounty.tokenAmount` (or set a consumed flag) in `_cancelBounty` and `_cancelFundingRequest`; also require `bounty.funded` in `closeBounty` and block `cancelFundRequest` after close.
