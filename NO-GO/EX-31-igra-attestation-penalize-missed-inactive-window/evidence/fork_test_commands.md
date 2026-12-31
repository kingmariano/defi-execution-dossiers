# Fork / simulation commands and results (EX-31)

All runs are read-only fork simulations in a throwaway `/tmp` copy of the wave-9 harness
(`research/campaigns/remaining-defi-categories/waves/wave_9/work/igra-attestation/fuzz` was only read/copied;
no repo files were modified). `IGRA_RPC_URL` is the public Igra RPC; no key is used or stored.

## 1. Live state + negative controls at pinned block 24820595
```
IGRA_RPC_URL=$RPC_URL forge test -vv --match-path test/Live.t.sol
```
Result: **4 passed** (`evidence/fork_test_live.log`)
- `test_live_state_24820595`: owner unchanged; staked = 117,120,198.284596995307515150 IGRA;
  effective = 116,543,530.910785432669220147; Diamond IGRA balance = 116,543,977.340225145627499227
  (surplus 446.429439712958279080 IGRA); 7 facets active including Challenger facet; victim status=1 Active;
  PendingExit status=3; PendingActivation status=2.
- `test_live_historical_call_now_reverts`: old historical window now reverts (`PenaltyWindowExpired`, 0xdedf0736).
- `test_live_pending_status_not_penalizable`: PendingExit attester reverts `AttesterNotActive` (0x4a717dae).
- `test_live_cannot_force_cancel_or_activate`: attacker `cancelExitRequest()` reverts `NoExitPending`
  (0xf9fb990b); `activate()` reverts `ActivationDelayNotPassed` (0xf57f3760).

## 2. Historical bug reproduction + negative control
```
IGRA_RPC_URL=$RPC_URL forge test --fork-url "$RPC_URL" --fork-block-number 24779823 \
  --match-test "test_penalizeMissed|test_knownPositive|test_pinned_state" -vv
```
Result: **4 passed** (`evidence/fork_test_historical.log`)
- `test_penalizeMissed_inactive_window_extracts_reward` (fork 23686749): attacker IGRA delta
  +579,294,693,625,795,684,807 wei = 579.294693625795684807 IGRA; victim penalties delta
  +1,158,589,387,251,591,369,614 wei; Diamond IGRA balance delta -reward.
- `test_penalizeMissed_reverts_while_victim_pendingExit` (fork 23686747): reverts `AttesterNotActive`.
- `test_pinned_state_and_authority` (fork 24779823): reproduces dossier pin numbers exactly.
- `test_knownPositive_vulnerableStakingMockDrains`: positive control on a known-vulnerable mock.

## 3. Unprivileged surface fuzz at live pin 24820595
```
IGRA_RPC_URL=$RPC_URL forge test --fork-url "$RPC_URL" --fork-block-number 24820595 \
  --match-test "test_fuzz_unprivileged_surface_no_profit|test_knownPositive_vulnerableStakingMockDrains" -vv
```
Result: **2 passed**, 1000 fuzz runs (`evidence/fork_test_negative_control.log`); no unprivileged IGRA/native
profit from tested claim/restake/register/exit/governance surfaces on the live Diamond; known-positive mock spikes.

## 4. Raw RPC calls at pinned block 24820595
Saved in `evidence/live_state.json` (block header hash `0xb1474a...`, timestamp 2026-12-22T00:02:47Z).
