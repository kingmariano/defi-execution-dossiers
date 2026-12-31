# EX-325 dossier `poc_contract` flaw (re-derived)

Source: `evidence/dossier_poc_contract_lib.rs` (copied from
`research/campaigns/remaining-defi-categories/waves/wave_43/work/racoon.bet/poc_contract/src/lib.rs`).

The contract's `instantiate` stores `pending.block = env.block.height` and sends a
submessage calling `router.play` in the same transaction. Its `reply` then queries
`game.get_job { player: contract, block: pending.block }` and reads
`game_output.amount_won`. If `amount_won` is zero (or `game_output` is null), it returns
`Err("LOSE_REVERT")`, reverting the whole transaction.

Deployed game wasm 801 (`code 801`, live data_hash matches local wasm SHA-256 in
`deployed_wasm_hash_check.json`) returns `game_output: null` when `get_job` is queried at
an env height equal to the job block. This is recorded in the dossier's own VM harness:

- `evidence/dossier_vm_harness_output.txt`, Test 1 first query (env height 59356229,
  job block 59356229): `get_job` returns raw job with `"game_output":null`.
- Test 1 at later heights 59356230 / 79345654 / 100000000: `get_job` returns computed
  `game_output` (`tail`, amount 0).
- Test 2: `reveal_job` at the same block returns empty `messages` and leaves storage
  unchanged; only later heights write game_output.

Therefore the reply in `poc_contract` always sees `game_output = null`, computes
`won = 0`, returns `Err("LOSE_REVERT")`, and reverts the entire `instantiate` + `play`
transaction. It cannot cherry-pick wins; it reverts every attempt.

A working selective-revert exploit would need a new contract that computes the exact
SHA-256→ChaCha20 outcome **before** calling `router.play`, from `env.block.time` plus the
public snapshot inputs (the snapshot contract `snapshot {}` execute is gated: a live
simulation from an EOA returned `InvalidGame`, see `snapshot_execute_gate_probe.json`).
No such contract is provided or tested by the dossier. Even if built, the live realizable
reserve is only ~$2.19 (see `reserve_valuation_calc.json`), below the $5 GO floor.
