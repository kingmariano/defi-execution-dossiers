# EX-33 — SatLayer (Cube LST Staking Hub) — Babylon Genesis (`bbn-1`)

**Verdict:** **NO-GO** · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:42:37Z / pinned height `5400983`
**Dossier:** `extractables/conditional/EX-33-satlayer-duplicate-batch-withdraw.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live on the exact deployed wasm:** `WithdrawUnstakedForBatches { batch_ids: [id, id] }` double-counts one released `UNSTAKE_WAIT_LIST[(sender,id)]` entitlement, so the hub pays `2X` and reduces `state.unclaimed_unstaked_balance` by `X`, stealing the shared released-but-unclaimed pool. Code_id `142` data_hash and local wasm SHA-256 still `A7D949…854B0`; `paused=false`.
- **Live cap:** `unclaimed_unstaked_balance = 122,852,493 ubbn = 122.852493 BABY`. At live BABY `$0.00437011` (CoinGecko 00:41:33Z; DefiLlama `$0.00436632`), **max gross profit = $0.5369**. The hub's `1,012,823,332 ubbn` free balance does **not** expand this: `checked_sub` enforces `A <= old unclaimed` (`A = X × rate`).
- **Cost/time:** all-in minimum capital **$0.5394** from ETH via Binance CEX; `unstaking_period = 183,600 s` = 51 h (maturity `2026-12-24T03:42:37Z` at pin). Full ETH→Babylon→ETH round trip after Binance's `0.00015 ETH` withdrawal fee leaves **+$0.3107** (and exploit proceeds `$1.0738` alone are below Binance ETH min `0.001 ETH = $1.4839` / USDC min `3 USDC`).
- **NO-GO:** profit is dust (< $5 threshold), locked >24 h (non-atomic), and repatriation economically dominated by fixed costs. Even if the attacker already holds BABY on Babylon, max net is ~$0.5369 for 51 h lock. What flips it: `unclaimed_unstaked_balance ≳ 1,144.136 BABY` (~$5 at current price, 9.31× current) from future unstake accrual, or a new deployment/param change, with an economical path. Complete guarded broadcast package is included.

## 1. Dossier re-derivation against live state

- **Chain/contract:** Babylon Genesis `bbn-1`; Cube LST Staking Hub `bbn1tng5u7fls4lyg356zkh2g32e80a286m8p2n0hqugc5467n9y6nksamehyj`, `code_id 142`, label `Cube LST Staking Hub`, admin/creator `bbn1txux76dh0c3flwk989xy2t040mksgksd9lch3h`.
- **Code hash/bytecode:** LCD `GET /cosmwasm/wasm/v1/code/142` → `code_info.data_hash = A7D949501909FABA40A939C12C18F7C0F18ED71298C3CA04E9A766BF9ED854B0`; base64 decode = 452,105 bytes; SHA-256 = `a7d949501909faba40a939c12c18f7c0f18ed71298c3ca04e9a766bf9ed854b0`. Matches dossier and the wasm executed locally (`evidence/hub142_wasm_sha256.txt`, replay `evidence/hub142_wasm_poc.log`). Exact bytecode unchanged.
- **Exact bug path in deployed code (source v1.0.0 matches code hash):**
  - `get_finished_amount_for_batches` iterates `batch_ids` and loads `UNSTAKE_WAIT_LIST.load(storage, (sender, batch_id))` **per list entry**, without dedup; `process_finished_amount` adds `lst_amount × lst_applied_exchange_rate` for every released history record.
  - `execute_withdraw_unstaked_impl`: calls `process_withdraw_rate` first (which releases caller's batch if `history.time <= block.time − unstaking_period`), computes `withdraw_amount`, then `unclaimed_unstaked_balance = actual_free_balance − withdraw_amount − left_over_unstaked_amount` with `checked_sub`. `remove_unstake_wait_list` removes only once, but duplicate entries already inflated `withdraw_amount`.
  - Cap: `withdraw_amount = 2A`; `left_over = (actual_free_balance − old_unclaimed) − A`; `new_unclaimed = old_unclaimed − A ≥ 0` ⇒ `A ≤ old_unclaimed = 122.852493 BABY`; withdrawal sends `2A ≤ 245.704986 BABY` (own principal + stolen shared pool).
- **Live state read (LCD at pinned head `5400983`, block time `2026-12-22T00:42:37.916Z`; raw in `evidence/pinned_state.json`):**
  - `state`: `lst_exchange_rate 1.18586665979148382`, `total_staked_amount 691,060,989,576`, `unclaimed_unstaked_balance 122,852,493`, `last_unbonded_time 1,796,216,718` (2026-12-02T13:05:18Z), `last_processed_batch 248`.
  - `parameters`: `epoch_length 36000`, `staking_coin_denom "ubbn"`, `unstaking_period 183600`, `paused false`.
  - `current_batch`: `id 249`, `requested_lst_token_amount 0`; `pending_delegation`: `pending_staking_amount 2,546,019`, `pending_unstaking_amount 0`.
  - bank balance: `1,012,823,332 ubbn`; `actual_free_balance = 1,010,277,313 ubbn`. cBABY: 6 decimals, `total_supply 582,747,633,446`, minter = hub. BVS cBABY vault balance `534,074,836,513`; reconciles.
  - `minimum_gas_price = 0.002 ubbn/gas` (`/cosmos/base/node/v1beta1/config`). Node is synced, `bbn-1`; latest head moved to `5,401,071` (00:56:49Z) while `unclaimed` stayed `122,852,493` through script preflight at 00:53:55Z.
- **Bug still present / path reachable:** yes: exact wasm, `paused=false`, `get_finished_amount_for_batches` callable via `ExecuteMsg::WithdrawUnstakedForBatches`; caller-specific wait-list entry is obtainable permissionlessly via `Stake`/`Unstake` (or buying cBABY). Admin `bbn1txux…lch3h` can upgrade/migrate/pause (guarded in preflight; privileged, not needed). No other guard found.
- **Live-state difference table:**

| Field | Dossier (pin 5,396,854) | Live (pin 5,400,983) | Difference |
|---|---:|---:|---|
| data_hash / wasm | A7D949…54B0 / 452,105 B | same | none |
| unclaimed_unstaked_balance | 122,852,493 ubbn | 122,852,493 ubbn | none |
| lst_exchange_rate | 1.185818654941022952 | 1.18586665979148382 | +0.004% rewards |
| total_staked_amount | 691,033,014,863 | 691,060,989,576 | +27,974,713 ubbn |
| current_batch id/requested | 249 / 0 | 249 / 0 | none |
| pending_staking_amount | 2,542,248 | 2,546,019 | +3,771 ubbn (balance still 1010.28 BABY) |
| bank balance | 1,012,823,332 | 1,012,823,332 | none |
| paused / epoch / unstaking | false / 36000 / 183600 | same | none |
| BABY price | $0.00445401009 | $0.00437011 (CG) / $0.00436632 (Llama) | -1.9% |
| gross pool USD | ~$0.5472 | **$0.536879** | -1.9% |
| on-chain state by exact height | — | LCD ignores `?height` for CosmWasm smart queries; reads taken at latest bracketed by identical head 5400983 before/after (UNVERIFIED historical pointer; unclaimed constant across all live reads and exact-wasm replay) | cosmetic |

- **PoC re-run on exact deployed wasm (fresh download, local CosmWasm VM):** `evidence/hub142_wasm_poc.log`: `[1]` single control sends `122,852,493 ubbn`, unclaimed remains `122,852,493`; `[1,1]` sends `245,704,986 ubbn`, unclaimed becomes `0`; `[2]` nonexistent reverts `No withdrawable assets are available yet`, state unchanged. This is direct execution of the live code hash, not a reimplementation. On-chain full wait not executed (no keys/broadcast; 51 h).

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → Babylon Genesis (primary: Binance CEX, live public network API captured in `evidence/routes_prices_fees.json`):**
- Route: send ETH on Ethereum to Binance ETH deposit (Ethereum simple transfer gas ~21,000 × 0.062 gwei ≈ **$0.0019**; ETH deposit enabled, dust `0.0000003 ETH`); spot swap ETH/USDT → **BABY** (assume 0.1% taker ≈ $0.00054 on $0.537 principal); withdraw **BABY** on network **`BABY` (Babylon)**: `withdrawFee 0.01 BABY` ($0.000044), `withdrawMin 10 BABY` (satisfied by 122.85 BABY), `minConfirm 1`, deposit/withdraw enabled (`busy=false`).
- Fee/time/minimum: total fixed+variable cost ≈ **$0.00252** (ETH gas $0.00194 + trade $0.00054 + BABY wd $0.000044); time ~5–15 min (Ethereum finality + exchange + 1 Babylon block ~10 s); minimum practical ~10 BABY + gas. Failure modes: CEX maintenance/KYC/region (Binance paused Babylon deposits/withdrawals 2026-12-02 and restored 2026-12-07 per status history — check live before sending); exchange account freeze; price slippage.
- **Gas-token acquisition:** native gas token BABY (`ubbn`); same BABY withdrawal yields gas (~0.0012–0.003 BABY for 3 txs at 300k–500k gas × 0.002 ubbn/gas); no separate swap needed when arriving via CEX.
- **Fallbacks:** OKX `BABY-BABYLON` (web listing: fee 0.0014 BABY, min 0.0001; not queried via raw API → **UNVERIFIED**), or IBC+DEX: Babylon ↔ Osmosis live IBC channel `channel-3` ↔ Osmosis `channel-101635` (clients `07-tendermint-3` ↔ `07-tendermint-3470`; `evidence/pinned_state.json`, `routes_prices_fees.json`). Osmosis PCL pools: #3535 `1,238.650893 BABY` + `4.632577 allUSDC` (spread 0.2%), #2921 `1,953.08 BABY` + `4.80449 ATOM`, #2906 `193.25 BABY` + `0.024818 OSMO`. Buying 123 BABY (~$0.54) in #3535 is ~10% of the BABY reserve ⇒ material price impact; #2921 deep in ATOM side but still small USD TVL. Babylon ↔ Noble `channel-1` ↔ Noble `channel-132` (USDC/CCTP), Cosmos Hub `channel-0`, Axelar available. On-chain Tower DEX/BabyDEX pools for BABY not depth-verified (`UNVERIFIED`; shallow risk). Fallback costs add ~$0.01–$0.10 relayer/gas + slippage; worse than Binance for $0.54 size.
- **Net after funding:** principal 122.852493 BABY = $0.536879; all-in capital = **$0.539396**.

**Babylon → ETH (reverse):**
- Route: send BABY from Babylon wallet to Binance `BABY` deposit (deposit enabled, 1 confirmation, no deposit fee), sell BABY/USDT→ETH (0.1%), withdraw ETH on Ethereum: **fee 0.00015 ETH = $0.22258**, **min 0.001 ETH = $1.48386** (`busy=false`, minConfirm 6). After exploit, total withdrawal 245.704986 BABY ≈ **$1.073758** < ETH min $1.48386; USDC Ethereum min 3 USDC / fee 0.7 USDC also > $1.073758; BSC USDC min 5 USDC. So a $1.07 proceed cannot be withdrawn alone without combining with pre-existing exchange balance.
- **Net after all costs (one ETH withdrawal fee):** `$1.073758 − $0.001074 sell fee − $0.222579 ETH fee − $0.001937 ETH funding gas − $0.000537 trade fee − $0.000044 BABY fee − $0.536879 principal` = **+$0.310709**. Holding proceeds on exchange (no ETH withdrawal): **+$0.533288**. Already holding BABY on Babylon (no cross-chain costs): **+$0.536875** after gas.
- **Fallbacks:** IBC BABY→Osmosis pool #3535/#2921→allUSDC→Noble→Ethereum CCTP; pool #3535 only 4.63 USDC / 1,238.65 BABY so selling 245.7 BABY (~10–20% of reserve) moves price materially and bridge/CCTP gas/min (~$0.05–$0.5) plus slippage can wipe most of $1.07. Failure modes: IBC channel closed/frozen, relayer downtime, pool slippage, CCTP attestation time.

## 3. Private mempool / front-running

- **Non-EVM: no private mempool exists.** Babylon Genesis is Cosmos SDK (`v4.8.0`, CometBFT); transactions gossip through validator mempools and are publicly visible before inclusion; there is no Flashbots/MEV Blocker-style private endpoint. `BBN_RPC_URL` is a node submission route only; it cannot hide the tx from validator gossip.
- **Mitigation:** (1) sign offline and submit directly to your own/trusted validator RPC rather than public LCD; (2) keep the initial `Stake`/`Unstake` setup low-profile and single-batch; (3) at maturity, submit `WithdrawUnstakedForBatches [id,id]` as early as possible in the first eligible block; (4) monitor `unclaimed_unstaked_balance` and `unstake_requests`; (5) fallback to safe single `WithdrawUnstaked {}` if front-run. (6) Use `BBN_FEE_UBBN=2000` (2× minimum for 500k gas) to avoid inclusion delay.
- **Copycat analysis:** the duplicate-withdraw call is sender-bound: `UNSTAKE_WAIT_LIST[(info.sender, batch_id)]` — another account cannot replay or steal the same batch by copying calldata. A copier would need its own 122.85 BABY principal, a 51 h unstake wait, and could only take ≤$0.5369; economically irrational for profit but possible as a grief. Risk is mainly a pre-existing released batch (none live at pin: current batch 249 not processed, last processed 248, `requested_lst_token_amount=0`). No MEV sandwich of Cosmos tx ordering beyond validator/pool ordering.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / fee | Result / math |
|---|---|---|
| Atomic flashloan of BABY/cBABY in one tx | Babylon Genesis is Cosmos SDK, no EVM/Aave/Balancer/Morpho; no known BABY/cBABY flashloan venue; any external bridge+LST lock cannot be repaid in one tx | **Impossible**: 183,600 s unstaking lock is stateful across blocks; atomic repayment impossible. No flashloan fee applicable. |
| Acquisition-only flashloan | Borrow BNB/USDC on another chain then bridge; needs ≤$0.54 principal; bridge cost $0.05–$0.5+; no lending market for BABY on Babylon (`UNVERIFIED` exhaustive absence) | **Unnecessary/worse**: capital is dust ($0.5379); borrowing adds fee/bridge and cannot remove 51 h wait. |
| LP / receipt token flashloan (cBABY as receipt) | cBABY CW20 transferable; no verified cBABY lending/DEX/AMM market on Babylon; even borrowed cBABY must be burned in `Unstake` and locked 51 h | **Impossible atomically**; would lock borrowed receipt, cannot repay; no verified lender. |
| Collateralized loop (deposit cBABY, borrow, repeat) | No verified Babylon lending market for cBABY; contract cap still `A ≤ old_unclaimed = 122.85 BABY` regardless of loop size | **Impossible / irrelevant**: maximum theft set by shared unclaimed pool, not by principal size; any borrow adds fee. |
| Non-atomic substitute | Own capital $0.5394 from ETH via CEX (or already-held BABY on Babylon) | **Feasible but dust/maturity-gated**: net +$0.3107 from ETH; +$0.5369 if BABY already on Babylon; 51 h lock. |

**Verdict:** flashloan **impossible** (non-atomic 51 h lock, no Babylon lender) and **unnecessary** (minimum capital $0.5394 is dust under $500). Flashloan fee = $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal `122.852493 BABY = $0.536879` + ETH funding gas `$0.001937` + CEX trade fee `$0.000537` + BABY withdrawal fee `$0.000044` + Babylon gas `$0.000005` = **$0.539402** (from ETH; **$0.5379** if BABY already on Babylon). Fits **$500** budget with $499.46 spare; no capital shortfall. (Default script 1% safety target uses $0.5315 principal, total $0.5340.)
- **Binding constraints:** (1) `unstaking_period = 183,600 s` (51 h lock; no permissionless shortcut), (2) dust profit `$0.5369` gross (< $5 threshold), (3) $1.0738 proceeds below CEX ETH min $1.4839 / USDC min $3, with $0.2226 ETH withdrawal fee if repatriated. Capital is **not** the binding constraint.
- **Loopability:** **No** (0 loops at current state). One-shot: after `WithdrawUnstakedForBatches` drains unclaimed to 0, the same duplicate call for another batch requires a new `old_unclaimed` from other users; `unclaimed` was constant `122,852,493` across the entire observed window (dossier pin 2026-12-21 13:39Z → live 2026-12-22 00:56Z). New loop requires new principal + new Unstake + another 183,600 s; refill is not guaranteed or manufacturable without other users' unstake accrual.
- **Loop math/decay:** Loop 0: max gross `$0.5369`, net from ETH `$0.3107`. After it, `unclaimed = 0`; cumulative gross cannot exceed `old_unclaimed` per epoch. Stop condition: `unclaimed × BABY_price ≤ $5` (current true: $0.537) or `< gas/fees` or code hash changes. Profit per loop is capped by unclaimed, not by trade size; increasing batch size above `A = old_unclaimed` reverts in `checked_sub`.

## 6. Maximum profit and siblings

- **Optimized size:** max accepted batch entitlement `A = min(pool_refill, old_unclaimed = 122.852493 BABY)`. Optimal cBABY to stake/burn `X = floor(122,852,493 / 1.18586665979148382) = 103,597,223` base units = 103.597223 cBABY. At current rate `1.1858666598`, `X × rate = 122.852493 BABY`. For a 1% rate-drift buffer (script default `SAFETY_BPS=100`), stake `121.623968 BABY` → `102.561250 cBABY`, theft `121.623968 BABY` (~$0.5315); buffer protects against rate rising over 51 h (if `X × new_rate > old_unclaimed`, `checked_sub` reverts).
- **Live-liquidity cap:** extraction capped by shared `unclaimed_unstaked_balance` 122.852493 BABY, NOT hub bank balance 1,012.823332 BABY; 1010.277313 actual free balance also includes other liabilities (`left_over_unstaked_amount`), which `checked_sub` subtracts. Sell/exit liquidity: Binance BABY/USDT is a listed liquid market (CoinGecko ticker; exact depth not measured), so 123–246 BABY ($0.54–$1.07) is negligible vs listed market depth; Osmosis pool #3535 only ~1,238.65 BABY/4.63 USDC is shallow (~5–12% impact at 123 BABY, more at 246 BABY) — CEX caps exit cost.
- **Sibling / duplicate table (grep + live/source checks):**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Cube LST Staking Hub (this) | Babylon Genesis | `bbn1tng…amehyj` | hub bank 1,012.82 BABY; unclaimed 122.852493 BABY; staked 691,061 BABY | **122.852493 BABY = $0.5369** (cap by unclaimed) | live, unpaused, exact wasm replay | `pinned_state.json`, `hub142_wasm_poc.log` |
| BVS cBABY vault / uniBTC vault | Babylon Genesis | `bbn1aexzn…zht5`, `bbn199v5…wmz4` | 534,074,836,513 cBABY; uniBTC 411,756 | 0 via this bug (no duplicate batch selector; holdings are other users' vault shares) | not a sibling | `pinned_state.json`; dossier reconciliation |
| SatLayer EVM pools (SatlayerPool v1 / V2) | Ethereum, BSC, Berachain, Bitlayer, Base, BOB, TAC | per dossier (`0x42a856…`, `0x50198b…`, `0x2E3c…`, `0xb577…`, `0x32fD…`, SLAY V2 `0xf803…`) | balances = receipt totalSupply (dossier inventory) | 0 duplicate-withdraw analogue | no duplicate batch path; cannot extract duplicate | dossier `evidence/evm_pool_inventory.json`; no EX duplicate |
| SatLayer Sui vaults satLBTC/satXBTC/satYBTC | Sui | `0x505ec4…`, `0x4c5508…`, `0x828dce…` | reconciles `balance = receipt supply + pending withdraw` | 0 | no duplicate withdraw path | dossier reconciliation; no EX duplicate |
| Other EX dossiers | all | — | — | — | no EX covers SatLayer/Cube/baby-lst except EX-33 | `grep` over `extractables/` |

- **Cap by real exit:** max gross $0.5369; subtracting on-chain gas only ~$0.000005 gives $0.536875; exit via Binance CEX fee/deposit min haircut $0.2226 yields net +$0.3107; exit via Osmosis shallow pool likely worse. Nothing larger exists to extract now.

## 7. Timing, locks and maturity

- **Best execution window:** now (state live); no oracle/epoch gate to manufacture for the theft itself. The `Unstake` call creates the batch history at current block time because `last_unbonded_time` is 19.5 days old (> `epoch_length 36,000 s`) and `current_batch.requested_lst_token_amount = 0`; `process_undelegations_for_batch` runs in the same `Unstake` tx and records `history.time = tx block time` for batch 249. After that the only gate is `history.time + 183,600 s` (checked in `process_withdraw_rate` inside `WithdrawUnstakedForBatches`).
- **Lock > 24 h:** yes **2.125 days (51 h)** minimum. At pinned head `2026-12-22T00:42:37Z` earliest maturity = **`2026-12-24T03:42:37Z`**; if executed ~00:50Z today, earliest withdraw ~`2026-12-24T03:50Z`. If another user unstakes first and resets `last_unbonded_time`, batch processing can wait up to `epoch_length 36,000 s` (10 h), so worst-case ~61 h from unstake.
- **Ways to shorten/bypass:** none found in contract: no early-exit flag, no secondary redemption, `ProcessWithdrawRequests` permissionless but enforces same cutoff, cBABY transfer only moves claim; admin could change `unstaking_period`/pause only privileged (`UpdateParams`, owner `bbn1txux…`). Smaller slice does not reduce time (same batch cutoff). Could exit cBABY on a DEX (if any) but no verified deep market and discount likely; not worth for dust.
- **Dated execution calendar (hypothetical; NO-GO):**
  - `T0 = 2026-12-22T00:45–01:00Z`: fund ~$0.54 ETH→Binance→BABY (5–15 min), or use existing BABY; `Stake` 121.623968–122.852493 BABY → cBABY (tx1); `Unstake` all cBABY (tx2) → wait-list `(attacker,249)`, history `249` released=false, time=T0.
  - `T0+51h ≈ 2026-12-24T03:45–04:00Z`: gate opens (`block.time ≥ history.time+183,600`). `WithdrawUnstakedForBatches {batch_ids:[249,249]}` (tx3) calls `process_withdraw_rate` (releases 249) and pays `2X*rate ≤ 245.704986 BABY`, sets unclaimed≈0.
  - `T0+51h+1 block (~10s)`: optional `ProcessWithdrawRequests` unnecessary; excess gas tx.
  - `T0+51h+~15–60 min`: send 245.7 BABY to Binance deposit, sell to USDT/ETH, withdraw ETH (min 0.001 ETH / fee 0.00015 ETH; combine with existing balance) or hold stable; net +$0.3107; if holding on exchange/extracting only gross, +$0.5333/$0.5369.
  - Stop/abort points: code hash change, `paused=true`, `unclaimed=0` before maturity, or CEX Babylon network suspended (then IBC fallback/abort).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hub admin (`bbn1txux…lch3h`) migrates/upgrades/pauses or changes rate/params, changing code hash or blocking withdraw | L | M | Preflight checks code_id/data hash/SHA-256/paused; abort if mismatch; small $0.54 exposure; no unprivileged role needed | Admin can still migrate/pause while funds locked; UNVERIFIED whether owner is multisig/contract vs EOA |
| Smart contract: exchange-rate drift over 51 h makes `X*rate_new > unclaimed`, duplicate withdraw reverts | M | M | 1% `SAFETY_BPS` buffer; fallback safe `WithdrawUnstaked {}` returns own principal at maturity | 1% buffer likely ample (~0.004% observed rate move/day) but extreme slashing/rebase could exceed; principal recoverable only after maturity |
| Execution: another Unstake before attacker's resets current batch/epoch timer; attacker's wait-list processed up to 36,000 s later, extending lock up to 61 h | M | M | Submit `Unstake` immediately; preflight `last_unbonded_time`/`current_batch`; monitor; no key race with self | Extra 0–10 h delay; principal lock extended; price exposure |
| MEV/front-running: competing released batch drains shared unclaimed before attacker's mature tx (no private mempool on Cosmos) | L | H | Submit at earliest eligible block to trusted validator RPC; sender-bound wait-list prevents calldata replay; dust ($0.54) makes competitor irrational; fallback single withdraw returns principal | Profit lost if front-run; gas loss; no private-mempool protection exists |
| Market: BABY price falls during 51 h lock / CEX spread; value of 122.85 BABY drops | M | L | Small size; price monitor; cannot hedge dust; accept negligible USD | Principal $0.54 exposed to BABY price; 20% drop costs ~$0.11 |
| Execution: low fee/nonce mismatch, LCD/RPC outage, Cosmos account sequence/empty balance | L | L | Fee 2000 ubbn = 2× min for 500k gas; preflight balance check; retry; own RPC | Retry/delay; gas loss few cents at most |
| Bridge/CEX counterparty: Binance suspends Babylon deposit/withdraw (historical Dec 2–7 2026), region/KYC block, account freeze | L | M | Check live status before sending; OKX/IBC Osmosis fallback; keep small amount; self-custody after withdrawal | Funds could be stuck on CEX; IBC route shallower/costlier |
| Liquidity/exit: Osmosis BABY pool #3535 shallow (1,238.65 BABY / 4.63 USDC); selling 245 BABY moves price | M | M | Use Binance BABY/USDT listed market (depth not measured); avoid shallow DEX for size; split if needed | DEX fallback loses >5–20% to slippage; CEX min withdrawal $1.48 blocks alone |
| Regulatory/legal: KYC/regional restrictions, BABY Seed Tag/listing status, token classification, exchange terms | M | M | Use lawful jurisdiction/venue; self-custody; small amount; not legal advice | Could block route or freeze account; can't fully mitigate |
| Counterparty/admin: single owner address controls hub config/validators/rewards; migration could reprice cBABY | L | M | Verify owner nature (UNVERIFIED); abort on code change; limited capital | Locked principal could be delayed/migrated; no insurance |
| Oracle/valuation: no on-chain price oracle in hub; USD relies on CoinGecko/DefiLlama off-chain | L | L | Cross-check two sources; verdict insensitive unless >10× price | Misvaluation of dust only; on-chain theft amount is fixed in BABY |

**Worst-case loss:** principal `122.852493 BABY` (`$0.5369`) + funding/gas `$0.0025` ≈ **$0.5394** (≈100% loss if hub migrates/locks or BABY→0), plus any optional CEX withdrawal fee only if a withdrawal is attempted post-maturity. No debt/leverage; no protocol funds are borrowed.

## 9. Execution package

- **Files:** `broadcast/README.md` (exact commands/env/addresses/expected output/abort/explorer/bridge/private-mempool/rollback), `broadcast/run.sh` (preflight, dry-run default, chain-id/code-hash/paused/fee checks, `CONFIRM_BROADCAST=YES` gate), `broadcast/tx.cjs` (CosmJS read-only preflight/plan/dry-run/stake/unstake/withdraw; broadcast only with `--broadcast` + gate), `broadcast/package.json` (dependencies; install outside repo), `broadcast/messages.json` (unsigned message templates + pinned example).
- **Exact commands/env:** see README: `npm install --prefix /tmp/satlayer-tx @cosmjs/cosmwasm@0.39.0 @cosmjs/proto-signing@0.39.0 @cosmjs/stargate@0.39.0 @cosmjs/encoding@0.39.0`; env names `BBN_RPC_URL`, `BBN_LCD_URL`, `BBN_MNEMONIC`, `BBN_ADDRESS`, `BBN_FEE_UBBN`, `BBN_GAS_LIMIT`, `SAFETY_BPS`, `BATCH_ID`, `CONFIRM_BROADCAST`, `NODE_PATH`, `BABY_PRICE_USD`. No secrets in files or commands (env expansion only).
- **Preflight checks:** chain `bbn-1`; hub code_id 142; LCD data_hash + SHA-256 match; paused false; denom `ubbn`; unclaimed>0; fee≥0.002 ubbn/gas; sender cBABY balance; unstake request/history release time for withdraw.
- **Expected output:** `evidence/broadcast_preflight.log` (height 5,401,053, 2026-12-22T00:53:55Z; unclaimed 122,852,493, code hash match true, paused false, batch 249, rate 1.1858666598); `evidence/broadcast_plan.log` (safe target 121,623,968 ubbn, cBABY 102,561,250, max gross 122.852493 BABY; `broadcast/messages.json`); `evidence/broadcast_dryrun.log` (same; no broadcast). `run.sh broadcast stake` without `CONFIRM_BROADCAST=YES` aborts (tested).
- **Simulation/fork evidence:** `evidence/hub142_wasm_poc.log` + `hub142_poc_main.rs` (local CosmWasm VM executing exact live wasm with live state values; controls `[1]`, `[1,1]`, `[2]`). No full mainnet fork exists for Babylon wasm state; exact wasm VM run is the direct evidence.
- **Private-mempool submission:** none exists on Cosmos; use trusted validator RPC in `BBN_RPC_URL`; see §3.
- **Rollback/exit:** if stake lands but unstake fails, hold cBABY and retry Unstake (or transfer cBABY; no instant redemption); if unstake lands but duplicate withdraw fails/rate drift, wait maturity then call safe `WithdrawUnstaked {}` single path to recover own `X*rate`; if admin pauses/migrates/code hash changes, abort and do not send further txs; if duplicate tx broadcast fails due fee/sequence, re-run preflight and retry with same account sequence (no double stake).

## 10. Verdict and reasoning

- **NO-GO — category `no_go`.** The dossier's bug and cap are correct, and the exact deployed wasm reproduces the drain (single control preserves unclaimed; `[1,1]` pays 245,704,986 ubbn and zeroes unclaimed; `[2]` reverts). The dossier's framing as "EXTRACTABLE / HIGH" severity by impact is misleading: the bug is **Low severity** economically (dossier itself notes ~$0.55). Decisive numbers at pinned state:
  - max gross = **122.852493 BABY = $0.536879**;
  - all-in capital = **$0.539396**;
  - net after CEX ETH round-trip = **+$0.310709** (< $5 threshold; ~16.1× below the $5 cutoff);
  - maturity = **2.125 days** (183,600 s), earliest **2026-12-24T03:42:37Z** at pin;
  - loop count now = **0** (one-shot; future loops depend on pool refill from other users).
- **Decisive blockers:** (1) profit dust < $5 (`$0.5369` gross max; threshold requires `1,144.136 BABY` unclaimed, 9.31× current); (2) 51 h non-atomic lock (>24 h) with no bypass; (3) ETH repatriation fixed cost `$0.2226` and min `0.001 ETH = $1.4839` exceed `$1.0738` proceeds, forcing combination with extra balance. Not a false negative: bug verified on exact wasm + live state; not a false positive: economic route fully priced and below brief's NO-GO thresholds.
- **What flips a NO-GO:** `unclaimed_unstaked_balance` grows to ≳ **1,144.136 BABY** (≥$5 at $0.00437011/BABY) from genuine future unstake accrual (or a new/upgraded deployment with a materially larger unclaimed pool), **and** an economical funding/repatriation route exists (CEX withdrawal min/fee compatible or deep IBC/DEX route); or admin/param change reduces `unstaking_period` below 24 h / removes lock; or a new permissionless trigger manufactures unclaimed. A trivial loop that repeatedly accrues ≥$5 per cycle would also flip if verified (current no).
- **Residual caveats parent must know:** LCD ignores `?height` for CosmWasm smart queries, so pinned state is latest bracketed by identical head 5400983 (unclaimed constant across all checks; exact wasm hash verified); no actual full-wait mainnet exploit due no keys/broadcast and 51 h; BABY price moves; CEX route KYC/status can change; hub owner multisig/contract status and Tower DEX BABY liquidity **UNVERIFIED**; OKX fee from web listing not raw API.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/pinned_state.json` | Raw LCD responses: block header 5400983 hash/time, head before/after, node min gas, code_142 summary (data_hash, 452,105 B, SHA-256), contract info, state, params, config, current_batch 249, pending_delegation, bank balance, cBABY token_info/minter/vault balances, vault contracts, IBC channels/clients; includes note that `?height` ignored (tested 5396854/5400865) |
| `evidence/hub142_wasm_sha256.txt` | Live wasm SHA-256 A7D949…54B0 / 452,105 B |
| `evidence/hub142_wasm_poc.log` | Fresh local CosmWasm VM run of exact live wasm: `[1]` pays 122,852,493 and preserves unclaimed; `[1,1]` pays 245,704,986 and unclaimed→0; `[2]` reverts `No withdrawable assets are available yet` |
| `evidence/hub142_poc_main.rs` | Harness source used for exact-wasm replay (cosmwasm-vm 2.3.7) |
| `evidence/routes_prices_fees.json` | Live CoinGecko/DefiLlama BABY price, Binance public network fee extract (BABY/USDC/ETH), Osmosis BABY pool data #3535/#2906/#2921, IBC Babylon↔Osmosis channel/client mapping + denom |
| `evidence/broadcast_preflight.log` | `tx.cjs preflight` output at height 5,401,053 (2026-12-22T00:53:55Z): code hash match, paused false, unclaimed 122,852,493, batch 249, fee sanity |
| `evidence/broadcast_plan.log` | `tx.cjs plan` output: safe target 121,623,968 ubbn, cBABY 102,561,250, max gross 122.852493 BABY, unsigned messages |
| `evidence/broadcast_dryrun.log` | `tx.cjs --dry-run` output (no key, no broadcast) |
| `evidence/calculations.md` | Exact cap derivation, arithmetic, difference table, gas/fees/net, maturity, risk worst-case |

**UNVERIFIED blockers in EX-33:** (a) exact state pointer at historical height on Babylon LCD (endpoint ignores `?height`; mitigated by identical head bracket and constant unclaimed, not independently proven via archive RPC); (b) full 51 h on-chain exploit transaction sequence never broadcast (no keys/broadcast; local exact-wasm VM proof + live state only); (c) hub owner `bbn1txux…lch3h` signer type/multisig and upgrade policy; (d) Tower DEX/BabyDEX BABY pool depths and cBABY secondary market; (e) OKX withdrawal fee/min (web listing only; Binance raw API verified); (f) real-time KYC/regional CEX availability; (g) exact BABY price at execution. None changes the $0.54 dust NO-GO.
