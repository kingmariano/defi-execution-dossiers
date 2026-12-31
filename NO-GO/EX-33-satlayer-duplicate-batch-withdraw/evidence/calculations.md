# EX-33 calculations and live-state differences

## Pinned reads
- Pinned block: `5400983`, header time `2026-12-22T00:42:37.916482951Z` (`evidence/pinned_state.json`).
- Contract: Cube LST Staking Hub `bbn1tng5u7fls4lyg356zkh2g32e80a286m8p2n0hqugc5467n9y6nksamehyj`, `code_id 142`.
- `code_info.data_hash` = `A7D949501909FABA40A939C12C18F7C0F18ED71298C3CA04E9A766BF9ED854B0`; decoded wasm 452,105 bytes; local SHA-256 = `a7d949501909faba40a939c12c18f7c0f18ed71298c3ca04e9a766bf9ed854b0` ⇒ exact match; code unchanged since dossier pin 5,396,854.
- Live state at pin: `unclaimed_unstaked_balance = 122,852,493 ubbn` (122.852493 BABY); `lst_exchange_rate = 1.18586665979148382`; `total_staked_amount = 691,060,989,576 ubbn`; `last_unbonded_time = 1,796,216,718` (2026-12-02T13:05:18Z); `last_processed_batch = 248`; `current_batch.id = 249`, `requested_lst_token_amount = 0`.
- Parameters: `epoch_length = 36,000 s`; `unstaking_period = 183,600 s` (51 h = 2.125 d); `staking_coin_denom = ubbn`; `paused = false`; node `minimum_gas_price = 0.002 ubbn/gas`.
- Hub bank balance = `1,012,823,332 ubbn`; `pending_staking_amount = 2,546,019 ubbn` ⇒ `actual_free_balance = 1,010,277,313 ubbn`. cBABY `token_info`: 6 decimals, total_supply `582,747,633,446`; minter = hub. BVS cBABY vault balance = `534,074,836,513`; reconciles with dossier.
- Live-state note: LCD `/cosmwasm/.../smart/...` ignores `?height` (verified `?height=5396854`/`5400865` returned latest state); pinned height is the head captured immediately before/after the latest reads (identical head 5400983). `unclaimed_unstaked_balance` was unchanged at all checks (5396854 dossier pin, 5400865 earlier live, 5400983 pin, 5401053 script preflight).

## Dossier vs live difference table
| Item | Dossier | Live at 5400983 / 00:42Z | Difference |
|---|---:|---:|---|
| code_id / data_hash | 142 / A7D9…54B0 | same; wasm SHA-256 matches | none |
| unclaimed_unstaked_balance | 122,852,493 ubbn | 122,852,493 ubbn | none |
| lst_exchange_rate | 1.185818654941022952 (dossier pin) | 1.18586665979148382 | +0.000048 (+0.004%, rewards) |
| total_staked_amount | 691,033,014,863 | 691,060,989,576 | +27,974,713 ubbn |
| current_batch id / requested | 249 / 0 | 249 / 0 | none |
| pending_staking_amount | 2,542,248 | 2,546,019 | +3,771 ubbn (still far below bank balance) |
| hub bank balance | 1,012,823,332 | 1,012,823,332 | none |
| paused / params | false / 36000 / 183600 | false / 36000 / 183600 | none |
| BABY price | $0.00445401009 | $0.00437011 CoinGecko (00:41:33Z); $0.00436632 DefiLlama (00:41:37Z) | -1.88% |
| gross pool USD | ~$0.5472 | 122.852493 × 0.00437011 = **$0.536879** | -1.9% |

## Cap derivation (exact)
Let `actual_free_balance` = hub bank − pending_staking. Let `old_unclaimed` = `state.unclaimed_unstaked_balance` at call = 122,852,493 ubbn. `process_withdraw_rate` sets `total_unstaked_amount = actual_free_balance − old_unclaimed`; it releases eligible batches (including attacker's own batch if eligible) subtracting `required = lst_token_amount × applied_rate`; returns `left_over_unstaked_amount = total_unstaked_amount − newly_released_required`.
For attacker's sole released batch with required amount `A = X × rate_applied`, duplicate `batch_ids=[id,id]` gives `withdraw_amount = 2A`. State update requires:
`new_unclaimed = actual_free_balance − 2A − left_over >= 0`
`= (actual_free_balance − left_over) − 2A`
`= (old_unclaimed + A) − 2A = old_unclaimed − A >= 0`.
Therefore `A <= old_unclaimed`; max theft is `old_unclaimed = 122.852493 BABY`. Withdraw pays `2A = 245.704986 BABY` (own principal + stolen pool). Values above `old_unclaimed` revert in `checked_sub`.

## Capital, gas and net
- Max theoretical cBABY amount `X = floor(122,852,493 / 1.18586665979148382) = 103,597,223` base units = 103.597223 cBABY.
- Principal to stake = 122.852493 BABY = 122,852,493 ubbn = **$0.536879** at $0.00437011.
- Script default SAFETY_BPS=100 (1% rate-drift buffer): target `121,623,968 ubbn` (121.623968 BABY; $0.53154), minted cBABY `102,561,250` base units (102.561250 cBABY). Buffer guards against exchange-rate rise over the 51 h wait; profit forfeited ~1.2285 BABY ($0.00537).
- On-chain gas: 3 txs × ~200–500k gas × 0.002 ubbn/gas ≈ 1,200–3,000 ubbn = 0.0012–0.003 BABY = $0.000005–$0.000013.
- ETH→Babylon funding via Binance (live public API): ETH simple transfer gas ~21,000 × 0.062 gwei = $0.00194; spot trade fee 0.1% = $0.000537; BABY withdrawal fee 0.01 BABY = $0.0000437; min withdrawal 10 BABY (satisfied). All-in minimum capital = 0.536879 + 0.001937 + 0.000537 + 0.0000437 = **$0.539396**.
- Repatriation via Binance: total after withdrawal = 245.704986 BABY = $1.073758; sell fee 0.1% = $0.001074; ETH withdrawal fee 0.00015 ETH × $1,483.86 = $0.222579; minimum ETH withdrawal 0.001 ETH = $1.48386 > $1.073758 proceeds (and USDC min 3 USDC > $1.073758), so proceeds alone cannot satisfy min; requires combining with pre-existing exchange balance.
- Net full CEX round-trip if one ETH withdrawal fee is incurred: `1.073758 − 0.001074 − 0.222579 − 0.001937 − 0.000537 − 0.0000437 − 0.536879 = $0.310709`.
- Net if held on exchange/sold to stable without ETH withdrawal fee: `$0.533288`.
- Net if attacker already holds BABY on Babylon: `$0.536879 − $0.000004 ≈ $0.536875`.
- $5 threshold at $0.00437011/BABY requires `5 / 0.00437011 = 1,144.136 BABY` unclaimed, i.e. **9.31×** the current pool; current max remains <$5.
- Loopability: one-shot. After duplicate withdraw, `unclaimed_unstaked_balance` → 0. Repeat only if other users later unstake/release and don't withdraw; each new loop requires new principal, new Unstake, and another 183,600 s wait; no guaranteed refill. Not loopable at current state.

## Maturity / timing
- Pinned head time `2026-12-22T00:42:37Z` + `unstaking_period 183,600 s` = **2026-12-24T03:42:37Z**. If Unstake is broadcast at ~`2026-12-22T00:50Z`, earliest withdraw ≈ `2026-12-24T03:50Z`.
- At pin `last_unbonded_time = 2026-12-02T13:05:18Z`, age 19.5 d > epoch_length 36,000 s and current_batch.requested=0, so the attacker's first `Unstake` both records and processes batch 249 immediately (`history.time = tx time`). If another user Unstakes first, attacker's batch creation can wait up to remaining epoch (≤36,000 s = 10 h) before history is created; then the 183,600 s wait starts from history time. Earliest no-race maturity 51 h; worst-case scheduling 61 h.
- Permissionless bypass? No. There is no secondary market/early-exit for the unstake wait in this contract; cBABY can be transferred but the unstake wait remains. `ProcessWithdrawRequests` is permissionless but cannot release before `history.time + 183,600`.

## Risk matrix arithmetic
- Worst-case attacker loss = principal 122.852493 BABY ($0.536879) + funding/gas $0.00252 if hub migrates/pauses or BABY → 0, ~$0.54 (plus optional CEX withdrawal fee only if attempted after maturity). No debt.
- Expected/median net at maturity from ETH treasury = +$0.3107 (still < $5); from pre-positioned BABY = +$0.5369 gross.
