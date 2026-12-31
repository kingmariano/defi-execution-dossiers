# EX-70 dispute dependency (independent negative controls)

- `openDispute()` in the pool's DisputeFacet requires only: pool finalized with `winner != 0`, within `endTime + DISPUTE_WINDOW` (7200 s), and caller has `userVotes[i][caller] > 0` for some option i.
- All **53/53** vulnerable non-AI pools have the pool owner as a voter (`evidence/live_state_pin.json`): e.g. 0x729b owner `0x8174a1…2bB` has `10,000,000` userVotes on options 1-4; big RAIN owner `0xddc271…39f` has 749,770 RAIN-share votes across options 1-3; live pool owner `0x5Ac77D…69f4` has 10M on options 1-3. Pool owners are non-empty accounts (EOA/smart account; e.g. 0xddc271 has 81-byte code and nonce 1; live owner EOA nonce 7).
- Fork at block 535522070 (`fork_test_dispute.t.sol`):
  - `testDisputeEndedUSDT`: attacker `closePool(999)` → owner `openDispute()` (10 USDT fee) → new resolver `chooseWinner(1)` → warp 7202 → attacker `claim()` → attacker PnL **-10,000,000 raw USDT (-10 USDT)**.
  - `testDisputeBigRAIN`: attacker `closePool(999)` → owner `openDispute()` (5,973.8593 RAIN fee) → resolver `chooseWinner(1)` → attacker PnL **-56,202.077502644738819929 RAIN (~$93.4)**.
  - `testDisputeLivePool`: attacker buys 3 USDT option-3 votes + `closePool(3)` → owner `openDispute()` (10 USDT) → resolver `chooseWinner(1)` → attacker PnL **-13 USDT**.
- A contested valid winner is decided by `disputeResolver` (`0x236372fb…` or `0x30C2c6…` per pool/fork); the dispute fee is refunded to the disputer when the final winner differs from the invalid 999, so the owner/voter can protect their pool at ~zero net cost while taking the attacker's bond.
- Therefore the dossier's "conditional on no dispute within 2h" is not a permissionless trigger we can manufacture: it is a victim-inaction dependency (all 53 owners are voters). The 2h wait cannot be shortened; `tooEarly()` is resolver-only.
