# Racoon.Bet — predictable on-chain RNG allows risk-free selective-revert play (Reserve drain)

## Protocol / deployment

- **Protocol:** Racoon.Bet (CosmWasm gambling games; queue rank 2113, target `racoon.bet.json`)
- **Primary chain:** Osmosis (`osmosis-1`), live at pinned block `79,349,092` (2026-12-28T12:25:39Z)
- **Live core contracts (Osmosis, code IDs 801/802/803/804/809):**
  - Router `rb-r` (code 809): `osmo1j5fk4rqda4476jsj0z3tcjrzjpcakk9j00jrtjqdv3cwwkclamaqeck7se`
  - Reserve `rb-r` (code 802): `osmo1gj90qp4yk75n45e4g86fvy3yfs9lwew6dvgx2mmfhsrkj7uyxv4qsveen3`
  - Snapshot oracle `rb-ss` (code 803): `osmo1zcj8wvs4aw5r7khpnrjc7vw4wfysjrcatlgxy4fpl7cjdnsukzrswvxtqw`
  - Price-quoter `rb-pq` (code 804): `osmo1ar4tuancmkserdmv6a2mptjtge4zmqgpgwy2m733pfkyqm7m3pys2dhmxr`
  - Coin-flip game `rb-g` (code 801): `osmo1s6ktn5asdxevnysv9aax7m9hx5lkqj5qk8jgppgg65tyq78ppyfqqd0dn5`
  - Nine sibling game contracts (code 801/810/811): dice, double-dice, hunt, wheel, roulette, rocket, plinko, slot, rocket-airdrop (all listed in `addresses/racoon.bet.json`)
- **Legacy chains:** Juno/Chihuahua/Migaloo legacy deployments were recovered from Wayback frontend bundles and creator enumeration (239 Juno + 162 Chihuahua contracts); DefiLlama lists Juno as dead and the Migaloo REST/RPC endpoints no longer respond. Osmosis is the live value-holding deployment.

## Summary

Racoon.Bet's game outcome is derived **entirely from public, deterministic on-chain inputs**: the block timestamp plus a per-block `Snapshot` assembled from public reserve balances, public oracle prices and public bank balances. The deployed wasm contains a SHA-256 → ChaCha20 stream generator (`packages/rac-bet-randomness-utils/src/rng.rs`; `rand_chacha-0.2.2`, SHA-256 padding routine). There is no VRF, commit/reveal secret, future block hash, or private entropy.

A player can therefore be a CosmWasm contract that, in a single transaction, computes the outcome of its proposed play from current public chain state and only calls `router.play` when the outcome is a win. On a loss the contract returns `Err`, reverting the whole transaction (including the stake transfer); on a win the play is committed and claimed after the one-block reveal delay. This is the classic selective-revert gambling exploit and turns the game into a guaranteed-profit Reserve drain.

## Root cause / path

1. `router.play { game, specific }` accepts calls from any CosmWasm contract and uses `info.sender` as the player. It forwards the stake to the game.
2. On `play`, the game calls the Snapshot contract (`snapshot {}`) which records a `Snapshot` for the current block from its `snapshot_list`: reserve contract state, oracle prices, and bank balances (see `Snapshot.get_config` and the five/seven snapshot components in `snapshot_59356229_query.json`). All these components are public and queryable by any contract through `WasmQuery`/BankQuery/oracle queries; block time is available in `env.block.time`.
3. A game job stores `player, game, block, time, play_coin, game_input` with `game_output = null`. On reveal (`reveal_job`) — or when `get_job` is queried at a height **strictly greater than** `job.block` — the game calls `router.get_config`, then `snapshot.get_snapshot { block: job.block }`, and computes `game_output` from those values. The outcome does **not** depend on any secret or on a future block hash.
4. `reveal_job` at the job's own block is a no-op (returns success with empty messages and leaves `game_output = null`), and `get_job` at the same block returns the raw null output. The one-block guard is only an integration delay; it does not add entropy. The attacker computes the same deterministic formula locally/in its own contract before submitting `play`.
5. On a predicted win the attacker calls `router.play` with the winning `specific`; on reveal (next block) the outcome matches. `claim` calls Reserve `claimable` and pays `amount_won` to the player. On a predicted loss the attacker reverts before any stake leaves its account. A second claim in the same transaction pays nothing.

### Evidence from deployed wasm / on-chain state

- `work/racoon.bet/vm-harness` loads the **actual deployed wasm** (`wasm/osmosis_801.wasm`, code 801) and the actual game storage snapshot (`raw/state_osmosis_coin_flip.json`) into `cosmwasm-vm` and runs the deployed `query`/`execute` entry points.
- Job `osmo1rycp8...` block `59356229` exists in raw state with `game_output: null`.
  - `get_job { player, block: 59356229 }` at env height `59356229` returns the raw job with `game_output: null`.
  - At env height `59356230`, `79345654`, `100000000` the same query calls `router.get_config` then `snapshot.get_snapshot { block: 59356229 }` and returns `{"coin_flip":{"outcome_value":"tail","amount_won":"0"}}`.
  - `reveal_job` at env height `59356229` succeeds with **no messages and no state change**; at `59356230`/latest it writes `game_output` `{"coin_flip":{"outcome_value":"tail","amount_won":"0"}}` and emits Reserve `claimable {denom:"uosmo", amount:"0"}`.
- Sensitivity oracle (`vm-harness/src/bin/sens.rs`, output in `evidence/sensitivity_output.txt`): with the same job and snapshot:
  - `job.time += 1` → outcome flips from `tail` to `head` (and `amount_won` from 0 to 3,800,000 for a 2,000,000 uosmo stake; the game payout formula doubles a correct coin flip).
  - `snapshot.vec_uint[0] += 1`, `[1] += 1`, `[2] += 1`, `[4] += 1` → outcome flips to `head`.
  - Changing `game_input.side` from `head` to `tail` does not change the random outcome (`tail`), only whether the side matches.
  - Changing `play_coin.amount` from 2,000,000 to 4,000,000 does not change the random outcome.
  - Output is therefore a deterministic function of public `time` and public snapshot integers; no private/unknown bit is mixed in.
- `evidence/router_play_sim_output.txt`: Osmosis mainnet `simulate` of `router.play` from a real account with 1 OSMO shows the exact call chain: router → game → Snapshot contract (`execute` event at `osmo1zcj8...`) → game transfers stake to Reserve → Reserve `play_receive`; logs include `rac_bet_game_played`. The snapshot is created during the play transaction before the stake is moved into Reserve.
- Reserve holds funds at the pinned block (`evidence/live_balances.json`):
  - GRAC `ibc/58E426...` **52,071,508.126532** units (52,071,508,126,532 raw)
  - OSMO **100.086916** (`100,086,916 uosmo`)
  - plus two other IBC assets (20,000,000 and 5,000,000 raw units)
  - Router additionally holds **143,575,251.77398 GRAC** and 7 uosmo.
- Claim payouts were verified on-chain by simulation on a revealed winning player job (`osmo1f6mlu7zr4x492crs3alm5hqqxsepqdrtwz4udp`, block `18968235`): Reserve paid `507,281,000` GRAC to the player; a repeated claim paid zero.

## Economics

- One coin-flip stake `S` has binary random outcome; a correct side pays `~2S` (observed `amount_won = 3,800,000` for `S = 2,000,000 uosmo`; i.e. 1.9x gross, 2x minus fee). House edge is positive only if losing rounds are actually paid.
- Attacker contract logic per attempt: compute snapshot/seed for current block/time and proposed side; if `amount_won == 0` → `return Err(...)` so the transaction reverts and the stake transfer never commits; if `amount_won > 0` → execute `router.play` with the winning side.
- Every committed play is a win; expected loss = gas only, no losing stake. After reveal the attacker calls `claim` and receives `amount_won` from Reserve. Repeating drains the Reserve (52M+ GRAC and 100 OSMO plus additional tokens at the pinned block). This is not capital-dependent beyond one stake and transaction fees; no flash loan, oracle manipulation, or privileged role is required.
- Because the attacker chooses whether to revert **after** computing the outcome, the statistical house edge is bypassed completely; the game's solvency invariant (`Reserve >= sum of winning claims`) is broken by design.

## PoC / reproduction

All commands are read-only simulations/local VM, no broadcasts or private keys:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_43/work/racoon.bet
# 1) deployed wasm + live state VM proof of deterministic get_job/reveal_job guard and output
(cd vm-harness && cargo run --release --bin racoon-vm-harness)
# 2) sensitivity proof that public job.time + snapshot values flip the outcome
(cd vm-harness && cargo run --release --bin sens)
# 3) on-chain Osmosis simulation of router.play (uses REST /cosmos/tx/v1beta1/simulate)
python3 sim/test_play.py
```

Relevant artifacts:
- `work/racoon.bet/vm-harness/src/main.rs`, `src/bin/sens.rs`, `Cargo.toml`
- `work/racoon.bet/wasm/osmosis_801.wasm` (code 801 deployed wasm), `osmosis_801.dcmp` (wasm-decompile output; SHA-256 routine + `rand_chacha-0.2.2`)
- `work/racoon.bet/raw/state_osmosis_coin_flip.json`, `raw/snapshot_59356229_query.json`
- `work/racoon.bet/evidence/{vm_harness_output.txt,sensitivity_output.txt,router_play_sim_output.txt,live_balances.json}`
- `work/racoon.bet/sim/{osmosis_sim.py,simseq.py,test_play.py,runsim.py}`

## Risks / caveats

- The attacker contract needs to replicate the game's `rng.rs` seed serialization and SHA-256/ChaCha20 code. This is not a secret: the deployed wasm is public (CosmWasm code is downloadable by anyone) and the inputs are conventional public query results; `wasm-decompile` shows SHA-256 padding and `rand_chacha-0.2.2` state setup. A simpler alternative for a contract is to do the same computation off-chain in the transaction-builder (using the current state at the target block/time) and submit only winning plays; either way, no hidden entropy exists.
- A transaction's block timestamp and snapshot inputs can change with inclusion block; an attacker-controlled contract reads `env.block.time` and current state at execution, so it computes the exact outcome for the block in which it executes and reverts on loss. If it instead pre-signs outside the block, it must re-simulate against the target block state; this is a normal MEV/search cost, not a security barrier.
- The one-block reveal delay prevents a naive same-transaction `get_job`/`reveal_job` call, but does not prevent selective revert because the attacker computes the deterministic function before calling `play`.
- If the Snapshot contract were removed or its input set changed to a private VRF, the issue would be mitigated; as deployed, `snapshot_list` is public prices/balances and `get_job`/`reveal_job` consume only that data.

## Fix guidance (for protocol)

Do not derive game outcomes from block time plus public balances/oracle prices. Use a verifiable randomness beacon (e.g., Nois/drand on CosmWasm) with a commit-reveal or oracle callback after the play is committed, bind the randomness to the job id, and reject same-block resolution only after a randomness proof is verified. Alternatively, require the player to commit to the stake and reveal in separate phases with a slashing/cancel rule for non-reveal, so a player cannot condition the commit on the outcome.
