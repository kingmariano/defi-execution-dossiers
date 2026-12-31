# ION DAO — abstain-only proposal passes (zero `opinions` threshold) and drains DAO treasury (`ion-dao`)

- **Verdict:** `EXTRACTABLE` — confidence **HIGH**
- **Protocol / category:** ION DAO (`ion-dao`) / Synthetics (track `basis-options`; actual deployed code is an Osmosis governance DAO + native ION staking contract, not a synthetics mint)
- **Chain:** Osmosis (`osmosis-1`)
- **Primary addresses (pinned height 78696538, 2026-12-21T21:16:42Z):**
  - ION governance / DAO contract: `osmo1k8re7jwz6rnnwrktnejdwkwnncte7ek7gt29gvnl3sdrg9mtnqkse6nmqm` — `code_id 1900`, `crates.io:ion-dao 0.0.2`, code hash `37BB98453DDF9495C2CDF9A2667D515164EF9E09B15385921EABA9270D148F3E`, chain admin `''` (none), holds **1,931,931,671 uion** (= 1,931.931671 ION) plus `2,100,008 uosmo`, `10,765,713` new-IBCX, `7,418,538` stIBCX, `3,000` old-IBCX and `5,000,000 ibc/C360...`.
  - ION staking contract: `osmo1yg8930mj8pk288lmkjex0qz85mj8wgtns5uzwyn2hs25pwdnw42sf745wc` — `code_id 2`, `crates.io:ion-stake 0.0.1`, hash `9306B0CE4AA88AB4E0750BBC42226231C423B8D36CA14DA752343A873DBC749A`; admin = DAO; bank balance 1,897,670,739 uion (staked total `BALANCE` = 1,722,266,657 uion; 175,404,082 uion pending claims).
  - DAO-controlled IBCX application contracts (admin, app `gov`, fee collector = DAO): new IBCX `osmo14klwqgkmackvx2tqa0trtg69dmy0nrg4ntq4gjgw2za4734r5seqjqm4gm` (`code_id 458`), stIBCX `osmo1xqw2sl9zk8a6pch0csaw78n4swg5ws8t62wc5qta4gnjxfqg6v2qcs243k` (`code_id 49`), old IBCX `osmo1yhd9tzp09d833u7ray4pc6wwp72aewtt2xwakszn3lzlf2klnlwscjwhxt` (`code_id 47`). These are an additional escalation surface (the DAO can pass a proposal containing `WasmMsg::UpdateAdmin`/`Migrate` against them); they are not counted in the primary USD figure.
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_14/work/ion-dao/poc/exploit_abstain.rs` (`all_abstain_proposal_passes_and_drains_treasury` + 10,000-case randomized `randomized_abstain_only_pass_property`), exact-source artifact `work/ion-dao/recon/ion_dao_v0.0.2.osmosis.wasm` (sha256 matches on-chain `code_id 1900`), run log `work/ion-dao/poc/test_output.txt`.
- **No EX number assigned** (parent assigns campaign EX IDs).

## Bug

In the deployed `ion-dao` v0.0.2 `Proposal::is_passed()` (`contracts/dao/src/proposal.rs` L182–193; unchanged by the F-ION-1 deposit-accounting patch that produced code_id 1900):

```rust
pub fn is_passed(&self) -> bool {
    if self.votes.total() < votes_needed(self.total_weight, self.threshold.quorum) {
        return false;
    }
    // remove abstain to calculate opinions
    let opinions = self.votes.total() - self.votes.abstain;
    let passed = self.votes.yes >= votes_needed(opinions, self.threshold.threshold);
    let vetoed = self.is_vetoed();
    !vetoed && passed
}
```

When **all cast votes are `Abstain`**, `opinions = votes.total() - votes.abstain = 0`. `votes_needed(0, 0.5)` computes `(0.5 * 0 + 1e9 - 1) / 1e9 = 0`, so `yes (0) >= 0` is **true**. Quorum is satisfied if the abstain weight reaches `quorum` (30%) of `total_weight` at proposal creation, and `veto = 0` is below the 30% veto threshold. The proposal therefore reaches `Status::Passed` after the 7-day voting period with **zero YES votes** and no one else voting.

The live config (`get_config`, height 78696538) is:
`threshold = 0.5`, `quorum = 0.3`, `veto_threshold = 0.3`, `voting_period = 604800s`, `deposit_period = 604800s`, `proposal_deposit = 500000 uion`, `proposal_min_deposit = 50000 uion`, `legacy_deposit_claim_cutoff_height = 66198261`.
Current height 78,696,538 is far above the cutoff, so new proposals are allowed (the v0.0.2 patch only quarantines claims for proposals created at/before the cutoff; `propose` rejects only `env.block.height <= cutoff`).

## Path (unprivileged)

1. **Acquire and stake ION.** Current total staked `STAKED_TOTAL = 1,722,266,657 uion` (1,722.266657 ION); `BALANCE == STAKED_TOTAL` so staking is 1:1 and voting power = staked shares. To meet quorum with only the attacker's stake `X`, choose `X` such that `X >= ceil(0.3 * (S + X))` where `S = 1,722,266,657`; i.e. `X >= ceil(3S/7) = 738,114,282 uion` (738.114282 ION). The PoC uses `X = 738,300,000 uion` (0.3 * 2,460,566,657 needs 738,169,998). Stake via permissionless `ExecuteMsg::Stake {}` on `osmo1yg...` before the proposal block (voting power snapshot is `vote_starts_at.height`).
2. **Create a proposal.** Call `ExecuteMsg::Propose` on `osmo1k8r...` with exactly `500000 uion` (0.5 ION; refundable after execution) and `msgs = [CosmosMsg::Bank(BankMsg::Send { to_address: attacker, amount: [{denom:"uion", amount:"1931931671"}] })]`. The attacker can also include `WasmMsg::UpdateAdmin` for controlled IBCX contracts. `Propose` immediately opens voting (deposit == `proposal_deposit`), with `total_weight` = current `STAKED_TOTAL` (includes attacker's stake).
3. **Vote `Abstain`.** Call `ExecuteMsg::Vote { proposal_id, vote: "abstain" }`. Voting power is looked up at `vote_starts_at.height`; the attacker's weight alone meets quorum.
4. **Wait 7 days** (`vote_ends_at = start + 604800s`). No other staker votes. The abstain-only votes pass `is_passed()`; the proposal status becomes `Passed`.
5. **Execute.** Anyone calls `ExecuteMsg::Execute { proposal_id }`; the DAO contract sends its full `uion` balance (1,931,931,671 uion) to the attacker and sets status `Executed` (so execution cannot replay). Call `ExecuteMsg::ClaimDeposit { proposal_id }` as the proposer to recover the 0.5 ION deposit (`deposit_claimable = true` after execute; the attacker's proposal is post-cutoff so the quarantine does not apply).
6. **Recover principal.** After `unstaking_duration = 1,209,600s` (14 days), call `Unstake` + `Claim` on the stake contract; since `BALANCE == STAKED_TOTAL` the principal returns 1:1 (less only rounding from any other donations; current values equal).

No admin/governance role or privileged signature is used: staking, propose, vote, execute, claim_deposit and the staking exit are all permissionless external entry points.

## Before / after state (PoC, exact deployed config)

From `work/ion-dao/poc/test_output.txt` (`cargo test -p ion-dao --lib exploit_abstain -- --nocapture`):

| Quantity | Before | After execute + claim + unstake |
|---|---|---|
| DAO uion balance | `1,931,931,671` uion | `0` (sent to attacker by passed proposal) |
| Attacker uion balance | `500,000` deposit only (0.5 ION), then staked `738,300,000` separately | `1,931,931,671 + 500,000 + 738,300,000` uion (treasury gain + deposit refund + principal recovery) |
| Proposal 1 status | `Open`, `votes = {yes:0,no:0,abstain:738300000,veto:0}`, `total_weight = 2,460,566,657` | `Passed` after 10-block test voting period, then `Executed` |
| Attacker net gain | — | **+1,931,931,671 uion = 1,931.931671 ION** (plus IBCX assets optional) |

PoC output:
```
EXPLOIT_OK: abstain-only vote (738300000 uion) passed; attacker net gain 1931931671 uion (1931.931671 ION)
PROPERTY_OK: abstain-only passing cases observed = 5032/10000
test result: ok. 2 passed; 0 failed
```

Live chain state at pinned height 78,696,538 (`work/ion-dao/recon/state_pin.json`): DAO `get_config`, `proposal_count = 39`, `token_balances = [{uion, 1931931671}]`, bank balance above; stake `total_value = 1722266657`, `total_power_at_height = 1722266657`, `get_config admin = osmo1k8r...`; contract info `code_id = 1900`, admin `''`; code 1900 `data_hash = 37BB...`; code 2 `data_hash = 9306...`.

## Economics

- **Gross extraction:** 1,931.931671 ION from the DAO contract (all of its uion). At DefiLlama `osmosis:uion` price **$3.5334396345876744** (timestamp 1797883729, 2026-12-21), this is **$6,826.36**. The DAO also holds 2.100008 OSMO, IBCX-denominated tokens, and `ibc/C360...` 5,000,000, and controls the three IBCX contracts (DefiLlama IBCX current TVL **$1,789.86**), which could be swept via Wasm admin/app-gov messages using the same passed proposal; conservative `net_usd` in the result counts only the uion treasury.
- **Capital / lockup:** attacker must source **≥738.114282 ION** (≈ **$2,608.1** at the same price; PoC uses 738.3 ION). The stake is not lost: it is recoverable after the 14-day `unstaking_duration` (1,209,600 s), and the 0.5 ION proposal deposit is refunded by `ClaimDeposit` after execution. The voting period is 7 days (604,800 s); the attacker can vote in the first block and immediately begin unstaking, so the capital lock is ~14 days. Opportunity cost at 5% APY ≈ $2,608 × 5% × 14/365 ≈ **$5.0**.
- **Acquisition cost/risk:** 738.1 ION is ~3.5% of the 21,293.015 ION total supply; sourcing it on Osmosis/OTC may incur slippage (even 10% slippage ≈ $261) or time. Gas on Osmosis is tiny (one stamp, ~0.01–0.05 OSMO; ION is a native token with no gas-denom contract interaction). Even under 20% acquisition slippage and 14 days of opportunity cost, net is ≈ **+$6,500**; `net_usd` reported conservatively as **6826.36**.
- **Gate — 7-day public vote:** the proposal is publicly visible and a single non-abstain vote (e.g., `No` or `Veto` with enough weight) can defeat the abstain-only condition (any `No` makes `opinions > 0` and `yes=0 < votes_needed(opinions, 50%)`; a `Veto` ≥ 30% of `total_weight` vetoes). The current top staker holds only 151.7 ION (8.8% of 1,722.27 staked) and there are 1,925 nonzero stakers; no single existing holder can veto alone, but coordinated holders could. Recent on-chain governance was dormant: proposals 22–39 (whitehat rescue proposals, July 2026) received only the proposer's 1 ION veto and no other votes. The exploit is permissionless and code-deterministic; execution depends on no other party voting during the 7-day window. All amounts/prices/pinned state are recorded above.

## PoC / reproduction

```bash
# Source used: n0sn0de/ion-dao-contracts dev (contains exact code_id 1900 artifact)
git clone https://github.com/n0sn0de/ion-dao-contracts /tmp/n0sn0de-ion
cd /tmp/n0sn0de-ion
# test file lives at:
# research/campaigns/remaining-defi-categories/waves/wave_14/work/ion-dao/poc/exploit_abstain.rs
cp <...>/work/ion-dao/poc/exploit_abstain.rs contracts/dao/src/tests/exploit_abstain.rs
# add `mod exploit_abstain;` to contracts/dao/src/tests/mod.rs
cargo test -p ion-dao --lib exploit_abstain -- --nocapture
```

The harness uses the exact v0.0.2 source (`contracts/dao` + `contracts/stake`, `cw-multi-test 0.13.4`, `cosmwasm-std 1.0.0`) and mirrors live parameters: threshold 50%, quorum 30%, veto 30%, vote/deposit periods `Height(10)` (time/height period type does not affect `is_passed`), min deposit 50,000 uion, proposal deposit 500,000 uion, existing stake 1,722,266,657 uion, attacker stake 738,300,000 uion, DAO treasury 1,931,931,671 uion. `work/ion-dao/recon/ion_dao_v0.0.2.osmosis.wasm` sha256 `37bb9845...` equals on-chain `code_id 1900` `data_hash` (Osmosis LCD), and the source commit/artifact from PR #3/#4/#6 is the reviewed F-ION-1 remediation that still leaves `proposal.rs` unchanged. `wasm2wat` of code 1900 confirms `ion_dao::proposal::Proposal`/`is_passed` symbols and the `execute` entrypoint; the 10,000-case property test over `Proposal::is_passed` with random weights/quorums/abstain/extra-no confirms the zero-threshold rule.

## Risks / limitations

- **Public-vote gate:** 7-day window; any non-abstain `No` defeats threshold, and a ≥30% `Veto` defeats it. Governance participation is historically near-zero (proposals 22–39), but a monitor can react. This is a timing/attention gate, not a privilege gate.
- **Capital/liquidity:** must source 738.114282 ION before proposal; 3.5% of total supply (21,293.015 ION). Price/slippage and ability to accumulate without moving the market are the main economic risks; ION price $3.53 is from DefiLlama coins and may move during the 14-day lock.
- **Pinned state:** all figures at height 78,696,538; re-check `STAKED_TOTAL` and DAO balance before execution (if total stake rises, required X rises proportionally; if DAO ION is moved, gross falls).
- **Patched contract caveat:** the adminless DAO was migrated to v0.0.2 for the separate F-ION-1 deposit-refund bug (Proposal 1024, 2026-07-13); that patch did **not** alter `is_passed`. Our finding is a second, still-live bug in the same code (no admin can pause/upgrade it because admin is empty). `legacy_deposit_claim_cutoff_height` only quarantines claims for proposals created at/before height 66,198,261; new proposals and new claims remain operational.
- **IBCX escalation not included in `net_usd`:** DAO is Wasm admin, application governor and fee collector of three IBCX contracts. A passed proposal can execute `WasmMsg::UpdateAdmin`/`Migrate` on them; their backing portfolios are not treated as DAO treasury and would be a separate loss. Not counted in the conservative 1,931.931671 ION figure.
