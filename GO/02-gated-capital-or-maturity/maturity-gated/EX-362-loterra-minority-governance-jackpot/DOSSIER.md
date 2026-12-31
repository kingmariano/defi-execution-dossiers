# LoTerra — low-turnout governance bypass drains lottery v2 ALTE jackpot

**Slug:** `loterra` (queue rank 2401, Launchpad/Lottery, `prediction-launchpad` track)
**Chain:** Terra Classic (`columbus-5`), pinned query block **31922206** (2026-12-28T18:57:20Z)
**Verdict:** EXTRACTABLE — confidence HIGH
**No EX number assigned (parent assigns).**

## Protocol

LoTerra is a Terra Classic lottery suite. The live lottery contract is `terra1q2k29wwcz055q4ftx4eucsq6tg9wtulprjg75w` (code id **2029**), holding **3,096,081,253 micro-ALTE (3,096.081253 ALTE)** and 0 USTC at the pinned block. Ticket registration costs USTC (`price_per_ticket_to_register = 1,000,000 uusd`); the contract also pays a separate ALTE jackpot proportional to its ALTE balance (`jackpot_alte`) to winners of the last completed round. ALTE is the live cw20-elastic token `terra15tztd7v9cmv0rhyh37g843j8vfuzp8kw0k5lqv` (code 416) with a Terraswap pool `terra18adm0emn6j3pnc90ldechhun62y898xrdmfgfz` holding 15,786.931332 ALTE / 12,312.942769 USTC.

Key contracts:

| Role | Address | Code |
|---|---|---|
| Lottery v2 (target) | `terra1q2k29wwcz055q4ftx4eucsq6tg9wtulprjg75w` | 2029 |
| New staking (vote weight oracle) | `terra1qkvrf79gvew3f0vl02qjxar4lkqmyaxhkulhe4` | 4375 |
| LOTA CW20 | `terra1ez46kxtulsdv07538fh5ra5xj8l68mu8eg24vr` | 184 |
| ALTE cw20-elastic | `terra15tztd7v9cmv0rhyh37g843j8vfuzp8kw0k5lqv` | 416 |
| Terrand step1 (drand beacon store) | `terra1s90fm6hmh5n9drvucvv076ldemlqhe032qtjdq` | 563 |
| Terrand step2 (BLS verifier) | `terra1hshgchrkr3xz6f8n9lw8rzf5zccrg0q0j564st` | 565 |
| Terraswap ALTE/USTC pool | `terra18adm0emn6j3pnc90ldechhun62y898xrdmfgfz` | pair |

Deployed code 2029 exports `interface_version_7`; its WAT disassembly (`work/loterra/poc/evidence/code_2029.wat`, downloaded from Terra Classic code id 2029) shows the vulnerable quorum logic at lines ~72000–72360: the 50% participation test is only enforced when `end_height > block.height`; if participation is `< 50%` and the poll has expired, execution falls through; the approval test then uses `yes_weight * 100 / (yes_weight + no_weight)` and `no_weight * 100 / (yes_weight + no_weight)`. Both `add-altered-jackpot` and `collect-forever` source branches in `LoTerra/loterra-contract` implement the same `execute_present_proposal` logic.

## Bug

`execute_present_proposal` in lottery v2:

```rust
let total_weight_bonded = total_weight(...); // new staking state.total_balance = 255,486,851,970
let total_vote_weight = store.weight_yes_vote + store.weight_no_vote;
...
if total_vote_weight * 100 / total_weight_bonded < 50 {
    // Ensure the proposal is ended
    if store.end_height > env.block.height {
        return Err("Proposal still in progress");
    }
}
if total_yes_weight_percentage < 50 || total_no_weight_percentage > 33 {
    return reject_proposal(...);
}
```

The quorum rule is inverted for an expired poll:
- Before expiry, low participation blocks presentation.
- At/after expiry, low participation does **not** reject; it merely skips the "still in progress" guard.
- Approval is then computed as a percentage of votes cast, not of total bonded weight. A single 1-micro-LOTA staker voting yes gives `yes% = 100`, `no% = 0`, so the proposal passes.
- There is no minimum stake, proposal deposit, or snapshot requirement. Voting requires only `user_total_weight > 0`, which is met by bonding 1 micro-LOTA into the new staking contract (current `total_balance` 255,486,851,970 micro-LOTA).
- Non-restricted proposal kinds (`LotteryEveryBlockTime`, `DrandWorkerFeePercentage`, `JackpotRewardPercentage`, `AmountToRegister`, `PrizePerRank`, `Bonus`, `BonusBurnRate`, `HolderFeePercentage`, `PollSurvey`) are creatable by anyone; only `SecurityMigration`, `DaoFunding`, and `StakingContractMigration` check `state.admin` and are blocked by the admin check (`admin` = `terra1th7wznjznnyck42v3eyma6cukqvrttsq75cu5a`, not renounced at the pinned block).

## Path (unprivileged)

1. Acquire any positive amount of LOTA (e.g. 1 micro-LOTA from the LOTA/USTC pool `terra1pn20mcwnmeyxf68vpt3cyel3n57qm9mp289jta`, reserves 117,233.211391 LOTA / 26,200.593973 USTC) and bond it through the LOTA CW20 `send` message to the new staking contract with `{"bond_stake":{}}`; attacker weight = 1 micro-LOTA.
2. Create non-restricted proposals (each poll ends at `start_height + poll_default_end_height` = `start + 90,000`):
   - `Poll { proposal: "JackpotRewardPercentage", amount: "100" }`
   - `Poll { proposal: "PrizePerRank", prize_per_rank: [0,0,0,0,0,100] }`
   - `Poll { proposal: "AmountToRegister", amount: "1" }`
   - `Poll { proposal: "LotteryEveryBlockTime", amount: "600" }`
   - (optional) `Poll { proposal: "HolderFeePercentage", amount: "0" }` to remove the 20% USTC holder fee.
3. Vote `{vote:{poll_id, approve:true}}` on each with the 1-micro-LOTA weight.
4. Wait until `block.height >= start_height + 90,000`. Call `PresentPoll{poll_id}` for each. Participation is `1*100/255,486,851,970 = 0 < 50%`, but expiry lets it through; `yes%=100`, `no%=0` → each poll becomes `Passed` and the config is updated.
5. Seed the lottery contract with a nonzero USTC balance (e.g. 1 USTC = 1,000,000 uusd). `Collect` refuses to pay when the USTC balance is zero (`Empty contract balance`). This seed is recoverable in the collect step (minus small fees).
6. Call `Play{}`. Because current `block_time_play = 1648170048` is in the past and Terrand already stores round 1757969, this advances `lottery_counter` 60 → 61 and sets `block_time_play = now + 600`; registration opens for round 61. (Worker fee on this legacy round is 100 micro-USTC to the existing worker.)
7. Before `block_time_play`, call `Register { combination: [32 combos], altered_bonus: null }` with 32 uusd. Use for each first hex digit `c` in `0..f` two combinations `c0aaaa` and `c1aaaa`. Whichever first character matches the winning combination, at least one of the two has a mismatching second character, so at least one ticket is rank 6 (one-character prefix match) under the post-`PrizePerRank` schedule.
8. After `block_time_play + ~90s`, fetch the public drand quicknet beacon for `round = floor((block_time_play - 1595431050)/30) + 3`, submit `Drand{round, previous_signature, signature}` to Terrand (`terra1s90...`, permissionless BLS verification), then call `Play{}` again. The contract stores `winning_combination` for round 61, sets `jackpot_reward = 100%` of USTC balance (minus the 1%×1% worker fee) and `jackpot_reward_alte = 100%` of ALTE balance = **3,096,081,253 micro-ALTE**, increments counter to 62, and sets `block_time_play = now + 600`.
9. Before `block_time_play - 300`, call `Claim{}`; it computes prefix matches against the winning combination and saves the attacker's `winner` ranks.
10. After `block_time_play - 300`, call `Collect{}`. `total_prize` for rank 6 is 100% of the weighted jackpot (divided only among attacker's own rank-6 entries if more than one matched), and `total_alte_prize` is 100% of `jackpot_reward_alte` (100% of contract ALTE; if two rank-6 entries split an odd jackpot, ≤1 micro-ALTE dust remains). The contract sends ~`3,096,081,253 micro-ALTE` to the attacker and the USTC prize net of the holder fee.

The existing round-60 player has combinations `["61d21b","3a167d"]`; the already-stored terrand round 1757969 randomness hashes to `...f0d653`, so the round-60 player has zero matching prefix and cannot claim the round-60 ALTE jackpot (100% of which is recomputed for round 61 after `Play2`).

## Before/after state

| State | Before | After |
|---|---:|---:|
| lottery v2 ALTE (`terra15tz...` balance of `terra1q2k...`) | 3,096,081,253 micro | 0 |
| lottery v2 USTC | 0 uusd | seeded, then paid out per schedule |
| attacker ALTE | 0 | 3,096,081,253 micro |
| lottery `jackpot_percentage_reward` | 30 | 100 |
| lottery `prize_rank_winner_percentage` | [50,39,7,2,1,1] | [0,0,0,0,0,100] |
| lottery `price_per_ticket_to_register` | 1,000,000 uusd | 1 uusd |
| lottery `every_block_time_play` | 302,400 s | 600 s |
| attacker staking weight | 0 | 1 micro-LOTA (cost negligible) |

## Economics

- **Extraction:** 3,096.081253 ALTE. Selling at the current Terraswap pool reserves (15,786,931,332 ALTE / 12,312,942,769 USTC, 0.3% swap fee) gives `12,312,942,769 * (3,096,081,253*997/1000) / (15,786,931,332 + 3,096,081,253*997/1000) = 2,013,778,784 uusd` ≈ **2,013.78 USTC**. Holding ALTE instead preserves the full 3,096.08 ALTE exposure.
- **Costs:** 1 micro-LOTA stake (negligible), 1 USTC temporary seed (net cost after 32 tickets + 20% holder fee: `-200,165 uusd` = **-0.200165 USTC**; optional `HolderFeePercentage=0` removes the 20% fee, leaving cost ~-199 micro-USTC), gas, and one legacy `Play` worker fee 100 micro-USTC. Net positive after gas/slippage.
- **Gate/timing:** poll expiry needs 90,000 blocks (~6.1 days at ~6.1 s/block on Columbus-5); then Play/register/wait ~600 s + beacon + Play/claim/wait 300 s. No privileged key is needed. If the existing admin or other stakers react, they can vote no (requires stake weight) or the admin can toggle `safe_lock`; this is a live governance race, not a permission requirement.

## Risks and liveness notes

- 90,000-block public exposure allows existing LOTA stakers to counter-vote or the admin to toggle `safe_lock`; however current staking total is 255,486,851,970 micro-LOTA and all 22 historical polls are settled with no active governance, and `safe_lock=false`.
- Terrand `Drand` is permissionless but needs a real drand quicknet beacon for the round tied to `block_time_play`; the round is published ~90 s after `block_time_play`.
- ALTE is cw20-elastic with `rebase_every=86400`; the collect step (at `block_time_play - 300`, ~600 s window) must not cross a rebase boundary so the stored `jackpot_alte` remains ≤ the then-current balance.
- ALTE pool depth caps immediate USTC exit; 3,096 ALTE is 19.6% of the pool's ALTE reserve, giving 2,013.78 USTC after 0.3% fee.

## PoC / reproduction

- Deployed wasm: `research/campaigns/remaining-defi-categories/waves/wave_49/work/loterra/poc/evidence/code_2029.wasm` (code 2029 from Terra Classic LCD).
- Governance-bypass VM harness: `research/campaigns/remaining-defi-categories/waves/wave_49/work/loterra/poc/` (Rust + cosmwasm-vm 1.5.11 `allow_interface_version_7`). GitHub Actions CI run **52378984785** executed the exact deployed code 2029 wasm (sha256 `89670edd902c9bae2b6c6f123a6fada395573ad230eba07b5a38d83c5d97a46e`) with live parameter values, created the four proposals above as `terra1attacker...`, voted with weight 1 using a mocked new-staking `Holder`/`State` query (live `total_balance=255486851970`), showed `PresentPoll` fails at `height=start+89,999` with `Proposal still in progress`, then showed it passes at `height=start+90,001` and the config query returns `jackpot_percentage_reward=100`, `prize_rank_winner_percentage=[0,0,0,0,0,100]`, `price_per_ticket_to_register="1"`, `every_block_time_play=600`. It also verifies negative controls: restricted `SecurityMigration` poll is rejected `Unauthorized`, and a zero-vote `PollSurvey` is rejected. CI output log: `work/loterra/ci-artifacts/run-52378984785/audit-ci-w49-loterra-poc2/ci-output/command-poc2.log` (contains both `POC_OK` lines).
- On-chain state commands/queries and WAT excerpt: `work/loterra/evidence/`; on-chain snapshots at block 31922206 (state values above).
- Reproduce at pinned state: query `config`, `jackpot_alte{lottery_id:59}`, `winner{lottery_id:59}` and ALTE `balance{address:lottery}`; inspect `work/loterra/evidence/state.json`.
