# Dumpfun Gamified Launcher (Solana) — unauthenticated `close_round` sweeps all lamports of a completed round (87% winner SOL, reset reward, rent and rolled-over per-token motherlode)

- **Target:** Dumpfun Gamified Launcher (DefiLlama `Gamified Mining`, queue rank 1020, wave 21 agent 10)
- **Chain / pinned snapshot:** Solana mainnet, slot **485,060,489** (clock `unixTimestamp = 1,798,041,853` in the LiteSVM snapshot; account graph `work/dumpfun-gamified-launcher/snap_accounts.json`, 106 accounts)
- **Program:** `Minefw2Nic7LBvSw9rN59e8wycUzrKMBF2PZzFHKsqd`
  - ProgramData: `DDoEbax4kefd6y4foiVotqBdaeRHkvVeY6ywjrAXwwft`
  - ELF sha256: `460efb8c49290e8d3a27d73e49f230efbc1ddaad90ca5e28c91ae52db3f59cc0`
  - Upgrade authority: `DepLoyrPCGSHMCueu5X32qAcuEetMweg9v4zXfrJ5HHj` (system account, 276,325,937 lamports; deployment slot 418,050,490)
- **VRF dependency:** `Vrf62517aBmho7x5KwLZmL4H4wJusdn3LGSRhrQXwG8` (ProgramData `CPKVt8PQHKVuij4NaHsCJYBuLMQTGTF1s3eG6zRotZL7`), config `4H7LvhZPKgAgF2jfms7fWAksDnifEWFMtep3vkQCMKim`
- **Verdict:** **EXTRACTABLE** — confidence **MEDIUM**. The code path is demonstrated on the deployed program and has already fired on mainnet (`close_round` swept 27,270,630 lamports including `16,203,750` 87%-winner SOL, `6,000,000` reset reward and `5,066,880` rent). Current exploitability is gated by VRF oracle liveness: no randomness fulfillment has been observed since roughly slot 430M (Jul 2026), and a 17 Dec 2026 request remains `Pending`.

## Primary vulnerable account set (the launch config with the largest pot)

| Role | Address |
|---|---|
| LaunchConfig (LC) | `7P8vw2EyLpdL7d4sCUHfLBfeH9yScQgpaBhTRSVUpE9e` |
| Token mint | `ArbktNdhAWoBPVQVf1L6hZjQucDs5fi2knX9mQeXZKuh` |
| MiningBoard | `Cpd16YtfYxj3HuzSRTztqtikhmwsj3KVtQVFJUZewKy2` |
| Current round (round 15) | `HHuprFaakDxkzAaEFxfGoyTiPX3oDmYvWDvg2Ss3usPN` |
| Next round PDA (reset target) | `GMHxs8LNaEMr9kagpaWaHKWFc5BKpTERAc7fKp7eXgCU` |
| VrfResult for round 15 | `g5WKqYCwu9i8h4ZMAesSo8SV3XT2MKpCfwFfScG3rAY` |
| Creator fee recipient | `FRs6bEk77UGVWrPy1NnryZyCmMeXZ3yEKKWhwj9F3KyC` |
| Protocol treasury | `jAvSW1LeQGauZ3rRkR8ysaH4ag3yAheX7vGGTb926vy` |
| GlobalMotherlode | `Ht3J3Q4RsirUqCoWLNBYU8kWk2KEm462Do9QKTQmEuqx` |
| Meteora cp-amm pool / pool authority | `FszhPwA41Q4A7JK7XN4aa6C2HvPEgE62a74oT3gJE5uA` / `HLnpSz9h2S4hiLQ43rnSD9XkcUThA7B8hQMKmDaiTLcC` |

At the snapshot the LC `7P8…` board (`Cpd16…`) held `2,672,774,000` lamports of per-token motherlode SOL (`2,713,160,880` total lamports including rent/fees), its round 15 PDA held `3,698,240` lamports (rent + round reward residue), and the global motherlode held `4,482,356` lamports of `accumulated_sol`. Other active launch configs hold smaller per-token motherlode pots:

- `CjCsFYhCng3Mm75ab8K4dJdAEUVBL1R9d4ob366V4QdC` / board `GU1dykbVVtDMEACpuZchPjKTYXPyLGM2igf8odjdGJNd` — `246,569,780` lamports;
- `EcPwpYLuSdnasmu6Y2NmKRdTaxawDRSLHkwgpTdRKNn7` / board `7EGjLdvzbs6FpE1bsdVegJ7WJnnUsMLHoPZ1qM3EJSvw` — `121,256,050` lamports;
- `AnfwwjgSf34ThfT5cmXHcABr2ZF8tX8qghS9m3UK4FuZ` / board `CZUNHGTyNUjGAM7Xe7R2Xc8jojqqXp7NK7ZDvMWj1JmZ` — `4,760,000` lamports.

## Bug / root cause

`close_round(round_id)` takes four accounts:

```text
authority (signer, writable), launch_config, mining_board, mining_round (writable)
```

and discriminator `[149, 14, 81, 88, 230, 226, 234, 37]` followed by the `u64 round_id`. Its only meaningful guard observed in the deployed program is that the referenced `mining_round` must be **completed**; it does **not**:

1. require `authority` to be the launch config creator, a stored admin/keeper, or the protocol treasury;
2. require `mining_round` to be the board's **current** round (or that the round has already had all winner/creator/platform liabilities paid);
3. cap the lamports transferred to the signer to round rent or to a documented close reward.

Instead it transfers **all lamports of the `mining_round` PDA** to `authority` and closes/empties it. The completed-round state is reached by the normal permissionless flow:

```text
request_reset_vrf(authority = any signer)
  → VRF oracle fulfills `vrf_result` (coordinator-signed `fulfill_random_words`)
  → pick_winner(authority = any signer)  // requires fulfilled VrfResult, writes round.slot_hash
  → wait round reset cooldown (3,600s / 3,600 slots tested)
  → reset(authority = any signer)        // creates next_round, moves old round to completed;
                                         // on the motherlode branch adds board.motherlode_sol
                                         // to the OLD round PDA's lamports
  → close_round(authority = attacker, old round_id)  // pays entire old round lamports to attacker
```

The critical coupled-state defect is that `reset` (a permissionless transition) leaves **old-round lamports that belong to winners/reset-reward/motherlode** sitting in the completed `mining_round` PDA, while `close_round` treats the completed PDA's **entire balance** as belonging to whoever signs the close. This is a direct instance of `NFT-08`/`NFT-09` and universal `U-02`/`U-04`/`U-11`: a permissionless state transition plus an under-constrained exit path lets an arbitrary signer take user and protocol liabilities.

## Demonstrated path and before/after state (deployed ELF, LiteSVM at slot 485,060,489)

The harness runs the **deployed** ELF (`minefw2.so`, sha256 above) in LiteSVM with the real pinned account graph (including the Meteora cp-amm and VRF programs for the non-exploit checks). Because the VRF oracle is dormant on current mainnet, the PoC model-changes only the already-requested `VrfResult` account: it sets the request to fulfilled and writes deterministic 32-byte randomness. This is the only model change; every other account is the pinned mainnet account. A 60-seed brute-force over that randomness found seed 13 triggers the motherlode rollover on LC `7P8…`.

### Lucky branch: motherlode rollover (seed 13)

Initial (deployed snapshot) state for `7P8…`:

```text
attacker               = 100,000,000,000 lamports (funded test account)
board Cpd16…           =   2,713,160,880 lamports (incl. 2,672,774,000 motherlode)
round 15 HHupr…        =       3,698,240 lamports
global motherlode      =       8,491,316 lamports
```

After `pick_winner` + `reset` (clock advanced +3,600s/slots):

```text
old round 15 HHupr…    =   2,676,472,240 lamports
  =   3,698,240 (round rent/reward residue)
    + 2,672,774,000 (board motherlode rolled into the OLD round)
attacker delta         =      -1,879,600 lamports (reset cost + tx fee)
board delta            =  -2,672,774,000 lamports
```

Then attacker calls `close_round(round_id = 15)` with accounts `[attacker signer/writable, LC 7P8, board Cpd16, round HHupr writable]`:

```text
close_round            = SUCCESS (cu 12,033 in historical tx; same path in harness)
old round 15 lamports  = 0
attacker final balance = 100,002,674,582,640 lamports
net vs initial 100,000,000,000 = +2,674,582,640 lamports (including pick/reset/close tx fees)
(harness prints +2,674,587,640 relative to the post-pick baseline)
board total delta      = -2,672,774,000 lamports
```

At the snapshot SOL price of about **$58.96** (DefiLlama `coingecko:solana` at timestamp 1,798,048,510), the net gain is **2.67458264 SOL ≈ $157.69** before any Solana priority fee. The attack needs no stake, NFT, token or allowlist; it only needs the permissionless VRF request to be fulfilled and to pay the low-cost pick/reset/close transaction fees (plus any request/fulfillment fee).

### Control branch: no motherlode trigger (seed 0)

Same calls with randomness that does **not** trigger the motherlode branch:

```text
seed 0 after reset: round_lamports=3,698,240  attacker_delta=-1,879,600  board_delta=0
seed 0 after close: ok=true  attacker_total_delta=+1,813,640 relative to post-pick baseline = +1,808,640 vs initial
```

Even without the motherlode, the closer still sweeps the completed round's entire `3,698,240` lamports (rent/reward residue) for a small net positive of `1,808,640` lamports vs initial (~$0.107). With a round that has active bets/winners, historical mainnet evidence shows the same close swept the 87%-winner SOL and reset reward.

### Historical mainnet confirmation

`program_sigs_all.json` (10,000 program signatures, fetched from mainnet) contains two consecutive-round reset/close transactions that prove the behavior on the live program, independent of the LiteSVM model change:

- **`66k2NAxa7j6s5gqhubAbGX6beNN697aNAqu17pH93aL7KvJnXeKDJLC9A6F5LpMXUDUwpiH3roVPHhCUNuRDEdCy`** (slot **465,720,052**, finalized, `err: null`): LC `Anf…` round 34 `reset` followed by `close_round`; the close transferred **27,270,630 lamports** to signer `5cKhxE8HJjp8Rf5RvjyvDwg11AVvAt4zA47SqJcgsa35`, decomposed as `16,203,750` (87% winner SOL) + `6,000,000` (reset reward) + `5,066,880` (rent).
- **`2TCghqvL7SnH6rvFFHxdmncFoMYjUH6VhU9PeoSx2EaVbvnMMLfwJUH8gbMdvdfULWPBpFVyjfQtZsGcGTow97SZ`** (slot **465,720,031**, finalized, `err: null`): LC `HZ2B…` round 14 reset + close; close swept **5,836,600 lamports**, including **769,720** of per-token motherlode.

These transactions show the exact permissionless `reset → close_round` sequence on mainnet and confirm that the close pays the completed round's full residual balance to its signer, including funds that economically belong to winners and the motherlode. They also explain why the bug has been latent in plain sight: the public keeper bots appear to be the only actors calling `close_round`, and each close is a small rent/reward sweep.

## Why it is not a VRF-prediction bug and why `buy_and_burn` is not the exploit

- **VRF trigger is legitimate:** `fulfill_random_words` rejects an attacker signer with `InvalidCoordinator` (6045) in the harness; the VRF coordinator must sign. The bug is after VRF fulfillment, in the unbounded lamport transfer of `close_round`.
- **`buy_and_burn` is bounded:** With real cp-amm accounts, `buy_and_burn` succeeds as any payer (attacker), but only spends the board's `buy/burn` pot. In the harness LC `7P8…` board went from `2,713,160,880` → `2,673,361,100` (spend `39,799,780` lamports) while the motherlode pot `2,672,774,000` remained. It cannot reach the board's `motherlode_sol` and cannot sweep the full board; it is not a path to the 2.67 SOL gain. Other `buy_and_burn` account substitutions are rejected (`AccountOwnedByWrongProgram` 3007 for wrong WSOL account; `AccountNotInitialized` 3012 when using an uninitialized WSOL account in our first attempt).

## Authorization checks that held (non-findings)

The following attacker-signed instructions were tested against the deployed program at the pinned snapshot and rejected:

| Attempt | Error | Line in program |
|---|---|---|
| `fulfill_random_words` attacker signer | `InvalidCoordinator` 6045 | `mining.rs:396` |
| `crank_claim` victim `DMF8…` → attacker token account | `ConstraintTokenOwner` 2015 | Anchor token owner constraint |
| `distribute_global_motherlode` attacker signer | `UnauthorizedDistributor` 6050 | `global_motherlode.rs:58` |
| `force_close_global_motherlode` attacker signer | `UnauthorizedAdmin` 6006 | `global_motherlode.rs:215` |
| `close_round` on not-yet-completed current round | `RoundNotCompleted` 6025 | `mining.rs:1260` |
| `claim_sol` attacker as authority / bogus miner seed | `ConstraintSeeds` 2006 | Anchor seeds constraint |
| `reset` with attacker `creator_fee_recipient` | `InvalidRecipient` 6010 | `mining.rs` reset recipient check |
| `reset` before cooldown | `ResetCooldownNotElapsed` 6048 | `mining.rs:499` |
| `deploy` with attacker `admin_fee_recipient` | `InvalidRecipient` 6010 | `mining.rs:228` |
| `update_fee_split` attacker | `UnauthorizedAdmin` 6006 | `admin.rs:133` |
| `add_admin` attacker | `UnauthorizedAdmin` 6006 | `admin.rs:16` |
| `claim_fees` attacker | `UnauthorizedAdmin` 6006 | `fees.rs:26` |
| `lock_position` attacker | `UnauthorizedAdmin` 6006 | `pool.rs:29` |
| `add_distribution_authority` attacker | `UnauthorizedAdmin` 6006 | `global_motherlode.rs:105` |
| `propose_admin` attacker | `UnauthorizedAdmin` 6006 | `global_motherlode.rs:170` |
| `crank_checkpoint` on current/other unfinished round | `RoundNotCompleted` 6025 | `mining.rs:978` |

The vulnerable close is therefore narrow and concrete: **any signer** can close a completed **old** round after `reset` has left lamports in it.

## Economics and gate

- **Gross extracted per successful lucky round on LC `7P8…`:** `2,676,472,240` lamports from the old round PDA; net after pick/reset/close tx fees `2,674,582,640` lamports = `2.67458264 SOL` ≈ **$157.69** at SOL $58.96.
- **Gross extracted without motherlode rollover:** `3,698,240` lamports round residue; net `1,808,640` lamports vs initial ≈ **$0.107**.
- **Historical comparable sweeps:** 0.027270630 SOL (≈$1.61) and 0.0058366 SOL (≈$0.34) on active betting rounds.
- **Costs:** three signature fees (≈5,000 lamports each at the pinned snapshot: pick/reset/close) plus the `reset` lamport cost observed in simulation (`1,879,600` lamports including the reset tx fee and the `pick_winner` fee separately); no flash loan, no capital lockup, no token purchase.
- **Oracle/timing gate (the main risk to the verdict):**
  1. A `request_reset_vrf` must exist and the VRF oracle must call `fulfill_random_words` for it. The on-chain VRF program is configured with coordinator/admin keys controlled by the project (`DepLoyr…` plus five authority keys at offsets 168/200/232/264/296 of config `4H7L…`); we hold none of those keys.
  2. The VRF backend has been dormant since about slot **430M** (last observed fulfillments in Jun/Jul 2026). A request created on **2026-12-17** (`6JPpGDQJAVXBirMrKZmy4AYzsuHjTYJF8ABJCSGrExkr`, tx `2mqq6LG…` slot 482,666,749) still reads **Pending**; its subscription `Chz4tcKKwYUov4RHkiocV5wps28yvrxaH7XMXrukiUgs` was subsequently canceled/closed.
  3. After fulfillment, `pick_winner` needs the round to be completed/eligibility checks; `reset` has a 3,600-second cooldown.
  4. The large motherlode branch is probabilistic per VRF outcome (1 of 60 engineered randomness seeds hit on the pinned `7P8…` state; historical `2TCgh…` shows the branch has fired for `HZ2B…`). Even a non-trigger round yields a small positive sweep of round residue.
- **Confidence rationale:** **MEDIUM**, not HIGH, because the displayed 2.67 SOL branch was proven against the deployed ELF with a model-changed `VrfResult` (the real coordinator signature cannot be produced) and the live VRF oracle is currently not fulfilling requests. The code defect and `close_round` behavior itself are independently confirmed by the deployed program simulation and two finalized mainnet transactions.

## PoC files / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_21/work/dumpfun-gamified-launcher/harness/`
  - `src/main.rs` — LiteSVM harness (106 real accounts; deployed `minefw2.so`; `cpamm.so` and `vrf625.so` for checks).
  - Run: `cd .../harness && cargo run --release` (the large `target/` build directory was removed during cleanup; `Cargo.toml`, `Cargo.lock`, `src/` and logs are retained).
  - Output: `run8.log` (all authorization checks; seed 0 / seed 13 reset+close; `buy_and_burn` control). Earlier runs `run1.log`–`run7.log` record the VRF/authority gating and the 60-seed motherlode brute-force.
- Snapshot state: `snap_accounts.json`, `accounts_all.json`, `launch_configs_decoded.json`, `program_sigs_all.json`, `tx_samples.json`.
- Program ELFs: `minefw2.so`, `cpamm.so`, `vrf625.so`; deployment facts in `work/dumpfun-gamified-launcher/` and `addresses/dumpfun-gamified-launcher.json`.

## Risks / caveats / recommended remediation

- **VRF liveness is the key blocker for realization:** while `fulfill_random_words` is not being signed, no new round can become completed and no fresh reset can be triggered. If the project resumes VRF or fulfills the pending request, the exploit becomes live immediately; the existing pending request `6JPpGDQJAVXBirMrKZmy4AYzsuHjTYJF8ABJCSGrExkr` is itself a candidate trigger if the project later fulfills it.
- **Model change is limited to VRF fulfillment:** in the harness we set only the `VrfResult` account's fulfilled flag and randomness; this is the exact post-oracle state. We did not modify the program, board, round or authority accounts.
- **Probabilistic motherlode branch:** the 2.67 SOL payout depends on `reset` taking the motherlode branch. The 60-seed sample found one hit; the exact on-chain probability is determined by the program's random-word → threshold logic and the board's `motherlode_sol`. The smaller close sweep path (historical 27M / 5.8M lamport closes) does not require the motherlode branch.
- **If intended as a keeper incentive:** `close_round` is at best an uncapped, unauthenticated keeper payment that can exceed rent by orders of magnitude and takes winner/reset/motherlode liabilities; at minimum it must be restricted to after all claims or capped to rent. The current deployed code has no such restriction.
- **Remediation:** restrict `close_round` to the current board's programmed close authority (creator/admin) or to a post-claim state, transfer only a fixed rent/close fee, and never pay residual reward/motherlode lamports to the caller; alternatively move residual lamports to the protocol treasury/next round explicitly before closing.
