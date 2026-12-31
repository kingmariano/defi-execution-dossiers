# SatLayer (Cube by SatLayer LST hub) — duplicate `batch_ids` in `WithdrawUnstakedForBatches` double-pays and drains `unclaimed_unstaked_balance`

## Identifier
- Campaign: remaining-defi-categories, wave 9, agent 11, target `satlayer` (queue rank 422)
- Verdict: **EXTRACTABLE / HIGH** (live unprivileged extraction; no EX number assigned here)
- Chain: Babylon Genesis (`bbn-1`), CosmWasm contract `bbn1tng5u7fls4lyg356zkh2g32e80a286m8p2n0hqugc5467n9y6nksamehyj`
- Contract: Cube LST Staking Hub, code_id `142`, label `Cube LST Staking Hub`, admin/creator `bbn1txux76dh0c3flwk989xy2t040mksgksd9lch3h`, instantiated at block height `29545`
- Exact deployed code: on-chain `code_info.data_hash = A7D949501909FABA40A939C12C18F7C0F18ED71298C3CA04E9A766BF9ED854B0` equals SHA-256 of the 452,105-byte wasm executed by the PoC (`work/satlayer/evidence/hub142_wasm_sha256.txt`). No source rebuild or model replacement was used for the PoC.
- Discovery path: DefiLlama `satlayer` adapter/Babylon vault list -> cBABY token `bbn17y5...` minter = Cube LST Hub `bbn1tng...`; docs `cube-by-satlayer.md`; GitHub `satlayer/baby-lst` (v1.0.0) and on-chain LCD queries.

## Addresses
| Role | Address | Evidence at block height 5396854 (2026-12-21T13:39:08Z) |
|---|---|---|
| Vulnerable hub | `bbn1tng5u7fls4lyg356zkh2g32e80a286m8p2n0hqugc5467n9y6nksamehyj` | code_id 142; bank balance `1,012,823,332 ubbn`; pending staking `2,542,248 ubbn`; actual free balance `1,010,281,084 ubbn` |
| cBABY LST token | `bbn17y5zvse30629t7r37xsdj73xsqp7qsdr7gpnh966wf5aslpn66rq5ekwsz` | CW20 code_id 27, `Cube Baby`/`cBABY`, 6 decimals, total_supply `582,747,633,446`; minter = hub |
| Reward dispatcher | `bbn14q5elxj4ghktt7d7d0uw0cs0gqyeay25h5fkree897gjm38gevxqp2sq97` | code_id 28; config owner `bbn1txux...` |
| Validators registry | `bbn1w2tythwkgxjc3v537jup59u7ygxcfcnxwu095d255dddljcyr6nspvpvew` | code_id 30; config owner `bbn1txux...` |
| BVS vault cBABY | `bbn1aexzn458dzh0lnuqdtzjtacq6tacnluz9ky643xdvw67en2yh97swjzht5` | BVS vault code_id 26, holds `534,074,836,513` cBABY = total_shares = total_assets; slashing false |
| BVS vault uniBTC | `bbn199v5hkf0c4rwqg0ce7ts5xqay30jtkw3akerrduvn8jadz2h4zjs4wmz4t` | BVS vault code_id 26, holds `411,756` uniBTC = total_shares = total_assets |

## Bug

The `WithdrawUnstakedForBatches { batch_ids: Vec<u64> }` execute path calls `get_finished_amount_for_batches` with the caller-supplied list. Unlike `get_finished_amount` (which iterates the caller's `UNSTAKE_WAIT_LIST` prefix once), `get_finished_amount_for_batches` loads `UNSTAKE_WAIT_LIST[(sender, batch_id)]` once **per supplied list entry**, without deduplication or validation:

```rust
// contracts/lst_staking_hub/src/state.rs (v1.0.0 tag, lines 66-83)
pub fn get_finished_amount_for_batches(
    storage: &dyn Storage,
    sender_addr: Addr,
    batch_ids: Vec<u64>,
) -> LstResult<(Uint128, Vec<u64>)> {
    let wait_list: Vec<(u64, Uint128)> = batch_ids
        .iter()
        .filter_map(|&batch_id| {
            UNSTAKE_WAIT_LIST
                .load(storage, (sender_addr.clone(), batch_id))
                .ok()
                .map(|lst_amount| (batch_id, lst_amount))
        })
        .collect();

    process_finished_amount(storage, wait_list)
}
```

`process_finished_amount` then adds each entry's converted amount unconditionally for every released batch:

```rust
// state.rs lines 86-110
for (batch_id, lst_amount) in wait_list {
    if let Ok(history) = read_unstake_history(storage, batch_id) {
        if history.released {
            deprecated_batches.push(batch_id);
            let amount = decimal_multiplication(lst_amount, history.lst_applied_exchange_rate);
            withdrawable_amount += amount;
        }
    }
}
```

`execute_withdraw_unstaked_impl` uses that inflated `withdraw_amount` before deleting the wait-list entry (deletion itself deduplicates naturally):

```rust
// contracts/lst_staking_hub/src/unstake.rs lines 438-489
let (withdraw_amount, deprecated_batches) = get_finished_amount_for_batches(
    deps.storage, info.sender.clone(), ids.clone())?;
...
remove_unstake_wait_list(deps.storage, deprecated_batches, info.sender.clone())?;
let unclaimed_unstaked_balance = actual_free_balance
    .checked_sub(withdraw_amount)?
    .checked_sub(left_over_unstaked_amount)?;
STATE.update(deps.storage, |mut state| { state.unclaimed_unstaked_balance = unclaimed_unstaked_balance; Ok(state) })?;
```

`process_withdraw_rate` runs first and releases the caller's own batch inside the same call if its `unstaking_period` (183,600 s) has elapsed. The released batch contributes `required_amount` to `left_over_unstaked_amount = total_unstaked_amount - required_amount`, while `actual_free_balance = hub_balance - pending_staking`. Therefore the maximum `withdraw_amount` accepted is:

```
actual_free_balance - left_over_unstaked_amount
  = old unclaimed_unstaked_balance + required_amount of the newly released batch
```

With `batch_ids = [id, id]`, `withdraw_amount = 2 * X` (where `X` is the caller's released batch entitlement). The attacker receives `X` of their own plus `X` stolen from the shared `unclaimed_unstaked_balance` (the pool of released-but-unclaimed entitlements belonging to all users). Repeating the duplicate `id` more times or using a larger batch can drain the whole `unclaimed_unstaked_balance`, bounded by `old unclaimed_unstaked_balance`; values above `old unclaimed + required_amount` revert due to `checked_sub`.

## PoC on the exact deployed wasm

Harness source: `work/satlayer/poc/{Cargo.toml,Cargo.lock,src/main.rs}` (cosmwasm-vm 2.3.7 `call_execute_raw` against `/tmp/hub142.wasm`, SHA-256 `a7d949...854b0`, fetched from LCD `/cosmwasm/wasm/v1/code/142`).

The harness sets state keys with the same layout as the deployed hub (raw items `state`, `parameters`, `config`, `current_batch`, `pending_delegation`; length-prefixed `unstake_history` + u64 BE and `unstake_wait_list` + address + u64 BE) and executes the real wasm `execute` entrypoint:
- contract mock balance: `1_000_000_000 ubbn`; pending staking `0`; rate normalized to `1.0` to isolate duplicate summation;
- `state.unclaimed_unstaked_balance = 122,852,493` (the exact live on-chain value); `last_processed_batch = 0`;
- unreleased batch `1` with `lst_token_amount = 122,852,493`, `time = 1,500,000,000`, `unstaking_period = 1,000`, env time `1,600,000,000`;
- caller `bbn1attacker...` has `UNSTAKE_WAIT_LIST[(attacker, 1)] = 122,852,493`;
- execute message `{"withdraw_unstaked_for_batches":{"batch_ids":[...]}}`.

Observed output (`work/satlayer/evidence/hub142_wasm_poc.log`):
| Call | Bank send to caller | `state.unclaimed_unstaked_balance` after |
|---|---:|---:|
| `batch_ids: [1]` (single control) | `122,852,493 ubbn` | `122,852,493` (unchanged) |
| `batch_ids: [1, 1]` (duplicate) | `245,704,986 ubbn` | `0` (drained `122,852,493`) |
| `batch_ids: [2]` (nonexistent, negative control) | error `No withdrawable assets are available yet` | `122,852,493` (unchanged) |

The duplicate call returns `Response` with `attributes amount=245704986` and a `BankMsg::Send` of `245704986 ubbn` to the caller; `STATE_AFTER` reports `unclaimed_unstaked_balance: "0"`. Single-batch control pays only the caller's own `122,852,493` and leaves the shared unclaimed balance untouched. This executes the exact on-chain code hash, so deployed-behaviour equivalence is direct.

## Live on-chain state and economics (pinned block height 5396854)

LCD reads at height `5396854` (`2026-12-21T13:39:08Z`):
- `parameters`: `epoch_length=36000` seconds, `unstaking_period=183600` seconds, `staking_coin_denom="ubbn"`, `paused=false`.
- `config`: owner `bbn1txux...`, reward dispatcher `bbn14q5...`, validators registry `bbn1w2ty...`, lst token `bbn17y5...`.
- `state`: `lst_exchange_rate=1.185818654941022952`, `total_staked_amount=691,033,014,863`, `unclaimed_unstaked_balance=122,852,493`, `last_processed_batch=248`, `last_unbonded_time=1796216718`.
- `current_batch`: id `249`, requested_lst_token_amount `0`; `pending_delegation`: pending_staking_amount `2,542,248`, pending_unstaking_amount `0`, staking_epoch_length_blocks `360`.
- Bank balance of hub: `1,012,823,332 ubbn`; actual free balance `= 1,012,823,332 - 2,542,248 = 1,010,281,084 ubbn`. `unclaimed_unstaked_balance` `122,852,493 ubbn` has been constant across earlier reads (earlier query returned the same value; exchange rate/total staked/epoch data advanced by rewards).
- cBABY `total_supply=582,747,633,446` (6 decimals); `supply * exchange_rate = 691,033,014,862.99999998...` matches `total_staked_amount=691,033,014,863` within Decimal rounding (`-1.96e-8`).
- BVS vaults reconcile exactly: cBABY vault balance/shares/assets `534,074,836,513`; uniBTC vault `411,756`; router `list_vaults` returns only these two whitelisted vaults.

Profit bound:
- Current maximum extractable from the shared pool is `unclaimed_unstaked_balance = 122,852,493 ubbn = 122.852493 BABY`.
- At BABY price `$0.00445401009` (timestamp `1797858622`, CoinGecko/DefiLlama price read), that is **~$0.547 gross**. Gas on Babylon (`minimum_gas_price=0.002 ubbn/gas`) for a ~200k-500k gas execute is ~0.0004–0.001 BABY (~$0.000002–0.000004); net positive, but tiny in USD terms.
- If other users' released-but-unclaimed entitlements later accumulate (e.g., after future unstake batches are processed), the same path can drain the entire `unclaimed_unstaked_balance` whenever it becomes non-zero; the vulnerability is repeatable.

Preconditions and practical steps:
1. Obtain `X` cBABY where `X * exchange_rate ≈ unclaimed_unstaked_balance` (about `103,601,xxx` cBABY at current rate; e.g., stake BABY to mint cBABY, or buy cBABY; recoverable principal).
2. Call `ExecuteMsg::Unstake { amount: X }`; wait for the batch to be processed by `ProcessUndelegations` after the epoch boundary (`epoch_length=36000 s`), creating `UNSTAKE_HISTORY[batch_id]` and adding `X` to the caller's `UNSTAKE_WAIT_LIST` entry for that batch id.
3. Wait `unstaking_period=183600 s` (~2.125 days) so the batch can be released by `process_withdraw_rate`.
4. Call `ExecuteMsg::WithdrawUnstakedForBatches { batch_ids: [id, id] }` as the caller. `process_withdraw_rate` marks the batch released in the same transaction; `get_finished_amount_for_batches` sums the caller's entry twice; contract sends `2*X*rate` (≈`245.704986 BABY` for the chosen X), of which `≈122.852493 BABY` is stolen shared `unclaimed_unstaked_balance`; attacker's own principal is returned and `state.unclaimed_unstaked_balance` becomes `0`.
5. Attacker can repeat for future `unclaimed_unstaked_balance` accrual. The attacker cannot take staked principal beyond `actual_free_balance - left_over` because of checked subtraction.

## Severity / confidence

- **EXTRACTABLE / HIGH** for a real, unprivileged, deterministic value transfer from other users' unclaimed unstaked balance. Current loss bounded to `122.85 BABY` (~$0.55), so severity by impact is **Low**; confidence is **HIGH** because the exact on-chain wasm code hash was executed in a CosmWasm VM with the live unclaimed balance and matching state layout, and showed the double payout and drain, with a single-batch control and negative control.
- No flash loan or privileged role is needed. The main practical cost is obtaining/engineering a released batch and waiting the unstaking period; principal is recoverable, so net gain is positive for the current 122.85 BABY pool (assuming cBABY can be acquired/staked at negligible slippage).

## State-inconsistency and audit notes

- Coupled state: `UNSTAKE_WAIT_LIST[(user,batch)]` (single entitlement) vs `state.unclaimed_unstaked_balance` (aggregate released-but-unclaimed pool) vs actual bank balance. `get_finished_amount_for_batches` treats repeated IDs as repeated entitlements; `remove_unstake_wait_list` removes once; `unclaimed_unstaked_balance` is decremented by the inflated amount. This is the classic state-inconsistency/no-dedup coupled-state bug.
- The single-ID path (`WithdrawUnstaked`) and the source `get_finished_amount` (prefix range over the caller's map) are not affected by duplicates; only the explicit `batch_ids` path is exploitable.
- EVM SatLayer pools (`SatlayerPool v1` on Ethereum/BSC/Berachain/Bitlayer/Base/BOB/TAC and `SatLayerPoolV2` SLAY vault on Ethereum) were checked: all token balances equal receipt `totalSupply` (and SLAY V2 balance minus receipt supply equals queued liabilities); no duplicate-batch analogue exists there. Sui vaults `satLBTC/satXBTC/satYBTC` reconcile exact `balance = receipt supply + pending withdraw_info sums`; no duplicate-withdraw path found. Informational: `SatLayerPoolV2.withdraw()` does not emit its declared `Withdraw` event, so event-based accounting sees `Deposit`/`WithdrawQueued` sums only; verified balance reconciliation still matches. This is an observability issue, not a loss.
- Skills applied: `state-inconsistency-auditor` flagged the coupled `UNSTAKE_WAIT_LIST` vs `unclaimed_unstaked_balance` accounting and duplicate caller-supplied key list; `feynman-auditor` questioned why `batch_ids` was trusted as a set without dedup and why `remove_unstake_wait_list` only removes once while `withdrawable_amount` sums every occurrence; `nemesis-auditor` combined the state reconciliation with on-chain released-batch flow (`process_withdraw_rate` same-call release) to confirm the live bound and executed exact deployed wasm.

## Falsifier / controls

- Falsifier (would overturn): the on-chain code_id 142 `data_hash` changes to a build that deduplicates `batch_ids` (or removes `WithdrawUnstakedForBatches`), **or** executing the exact current wasm with `batch_ids=[id,id]` for a released caller batch sends only `1*X` and leaves `unclaimed_unstaked_balance` unchanged. We executed `[1,1]` against the exact current wasm and observed `245,704,986 ubbn` sent with unclaimed falling `122,852,493 -> 0`, so the falsifier is not met.
- Negative/control: `[1]` sends only `122,852,493` and leaves unclaimed `122,852,493`; nonexistent `[2]` reverts with `No withdrawable assets are available yet` and leaves unclaimed unchanged. Source-level unit test attempt also failed to finish within timeout and was abandoned; the exact-wasm harness is the proof used.
- On-chain exploration limits: no mainnet broadcast was made; all reads were read-only LCD/RPC/GraphQL. The live exploit was not simulated with a real cBABY holder/epoch wait on mainnet (would require waiting 2.5 days); instead the exact deployed wasm was executed locally with the live state values and the same state layout.

## Remediation

1. Deduplicate `batch_ids` before loading/processing, or reject duplicate IDs:
   ```rust
   let mut unique_ids = batch_ids.clone();
   unique_ids.sort_unstable();
   unique_ids.dedup();
   ```
   (or a `BTreeSet<u64>`) and pass only unique IDs to `get_finished_amount_for_batches`, or dedupe inside `get_finished_amount_for_batches`.
2. Add a unit test asserting `[id,id]` withdraws exactly one batch entitlement and leaves `unclaimed_unstaked_balance` unchanged for a single batch.
3. Consider adding a check that each id is unique and that `withdraw_amount <= unclaimed_unstaked_balance + newly_released_required` explicitly with a clear error (the checked_sub already prevents over-withdrawal but is the only cap).

## Reproduce

```bash
# exact deployed wasm download (Babylon LCD)
curl -s https://babylon-api.polkachu.com/cosmwasm/wasm/v1/code/142 | jq -r .data | base64 -d > /tmp/hub142.wasm
sha256sum /tmp/hub142.wasm
# a7d949501909faba40a939c12c18f7c0f18ed71298c3ca04e9a766bf9ed854b0  /tmp/hub142.wasm

# harness (source in work/satlayer/poc, Cargo.toml deps cosmwasm-vm =2.3.7)
cd .../waves/wave_9/work/satlayer/poc && cargo run --release /tmp/hub142.wasm 1
cargo run --release /tmp/hub142.wasm 1,1
cargo run --release /tmp/hub142.wasm 2
```

Evidence files:
- `waves/wave_9/work/satlayer/evidence/hub142_wasm_poc.log`
- `waves/wave_9/work/satlayer/evidence/hub142_wasm_sha256.txt`
- `waves/wave_9/work/satlayer/evidence/state_pinned.json`
- `waves/wave_9/work/satlayer/poc/src/main.rs` (+ `Cargo.toml`, `Cargo.lock`)
