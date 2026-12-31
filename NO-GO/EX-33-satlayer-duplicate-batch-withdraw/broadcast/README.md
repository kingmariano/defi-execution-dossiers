# EX-33 SatLayer / Cube LST Staking Hub — guarded Babylon Genesis tx package (NO-GO)

**Verdict:** NO-GO · **Category:** `no_go` · **Chain:** Babylon Genesis (`bbn-1`) · **Pinned height:**

`5400983` (block header `2026-12-22T00:42:37Z`; LCD ignores `?height` for smart queries, so state was read at latest bracketed by identical head before/after; `unclaimed_unstaked_balance = 122,852,493 ubbn` was constant from dossier pin 5,396,854 to 5,401,053).

This is a complete guarded non-EVM execution package. The bug is live on the exact deployed wasm (`code_id 142`, SHA-256 `a7d949...854b0`), but the extractable pool is **122.852493 BABY ≈ $0.5369 gross**, and the required `unstaking_period = 183,600 s` (51 h / 2.125 d) makes it dust + maturity-gated. Do **not** broadcast without reading `REPORT.md`.

## Addresses / constants

| Role | Value |
|---|---|
| Chain | `bbn-1` (Babylon Genesis), native gas denom `ubbn` (6 decimals, `1 BABY = 1e6 ubbn`) |
| Cube LST Staking Hub | `bbn1tng5u7fls4lyg356zkh2g32e80a286m8p2n0hqugc5467n9y6nksamehyj` (the actual hub: `bbn1tng5u7fls4lyg356zkh2g32e80a286m8p2n0hqugc5467n9y6nksamehyj`) |
| cBABY CW20 | `bbn17y5zvse30629t7r37xsdj73xsqp7qsdr7gpnh966wf5aslpn66rq5ekwsz` |
| Code id / expected data hash | `142` / `A7D949501909FABA40A939C12C18F7C0F18ED71298C3CA04E9A766BF9ED854B0` |
| Hub admin / owner | `bbn1txux76dh0c3flwk989xy2t040mksgksd9lch3h` (privileged upgrade/migrate/pause) |
| Explorer | https://www.mintscan.io/babylon/address/bbn1tng5u7fls4lyg356zkh2g32e80a286m8p2n0hqugc5467n9y6nksamehyj |
| LCD / RPC defaults | `https://babylon-api.polkachu.com` / `https://babylon-rpc.polkachu.com` |

## Environment (names only — never store secrets in this folder)

- `BBN_RPC_URL` — Babylon Tendermint RPC (default `https://babylon-rpc.polkachu.com`)
- `BBN_LCD_URL` — Babylon LCD REST for code-hash check (default `https://babylon-api.polkachu.com`)
- `BBN_MNEMONIC` — 24-word Cosmos mnemonic (`bbn` prefix); required only for signing/broadcast. Never printed.
- `BBN_ADDRESS` — optional read-only sender address for plan/withdraw dry-run without mnemonic.
- `BBN_FEE_UBBN` (default `2000`), `BBN_GAS_LIMIT` (default `500000`) — fee must be ≥ `gas_limit × 0.002 ubbn/gas` (1000 ubbn for 500k gas); default 2000 is 2× minimum.
- `SAFETY_BPS` (default `100` = 1% rate-drift buffer for the 51 h wait), `BATCH_ID` (withdraw step), `CONFIRM_BROADCAST=YES` (broadcast gate), `BABY_PRICE_USD` (optional display).
- `NODE_PATH` — CosmJS install directory installed **outside** the repo (default `/tmp/satlayer-tx/node_modules`).

## Install and exact commands

```bash
# Install CosmJS outside the repo (no node_modules in output):
npm install --prefix /tmp/satlayer-tx \
  @cosmjs/cosmwasm@0.39.0 @cosmjs/proto-signing@0.39.0 \
  @cosmjs/stargate@0.39.0 @cosmjs/encoding@0.39.0

cd execution-campaign/reports/EX-33-satlayer-duplicate-batch-withdraw/broadcast

# 1. Read-only preflight (no key; checks chain bbn-1, code hash, paused=false, state):
./run.sh preflight

# 2. Plan / unsigned messages (no key; recomputes X from live state):
BABY_PRICE_USD=0.00437011 ./run.sh plan

# 3. Dry-run (default; no broadcast; attempts read-only simulate only if BBN_MNEMONIC set):
BABY_PRICE_USD=0.00437011 ./run.sh --dry-run

# 4. Broadcast steps (guarded — only after reading REPORT.md; NO-GO):
#    Step 1: stake `safe_target_ubbn` (e.g. 121,623,968 ubbn at pinned state) -> cBABY
CONFIRM_BROADCAST=YES BBN_MNEMONIC="$BBN_MNEMONIC" ./run.sh broadcast stake
#    Step 2 (immediately after, same account): Unstake cBABY; wait epoch/batch processing (at
#    pinned state last_unbonded_time is old, so the first Unstake processes the batch immediately
#    at history.time=now; still wait unstaking_period=183,600 s):
CONFIRM_BROADCAST=YES BBN_MNEMONIC="$BBN_MNEMONIC" ./run.sh broadcast unstake
#    Step 3 (earliest at history.time + 183,600 s; verify batch id from `preflight`/unstake output):
CONFIRM_BROADCAST=YES BBN_MNEMONIC="$BBN_MNEMONIC" BATCH_ID=249 ./run.sh broadcast withdraw
```

Direct script form (same guard): `NODE_PATH=/tmp/satlayer-tx/node_modules node tx.cjs preflight|plan|--dry-run|stake|unstake|withdraw`; `--broadcast` only with `CONFIRM_BROADCAST=YES` and `BBN_MNEMONIC`.

## Expected output

- `preflight`: `chain_id: "bbn-1"`, `code_hash_match: true`, `wasm_bytes: 452105`, `paused: false`, `epoch_length_s: 36000`, `unstaking_period_s: 183600`, `unclaimed_unstaked_balance_ubbn: "122852493"` (122.852493 BABY), `ls_exchange_rate ≈ 1.18586666`, `current_batch_id: 249`, `pending_staking_amount_ubbn` small (~2.5M) — still far below hub bank `1,012,823,332 ubbn`. See `evidence/broadcast_preflight.log` (example height `5,401,053`, 2026-12-22T00:53:55Z).
- `plan` with default 1% buffer: `safe_target_ubbn: "121623968"` (121.623968 BABY), `stake_cbaby_minted_base_units: "102561250"` (102.56125 cBABY), `max_gross_profit_baby: 122.852493`; `expected_batch_id: 249`; duplicate withdraw message `{"withdraw_unstaked_for_batches":{"batch_ids":[249,249]}}`. See `evidence/broadcast_plan.log`.
- At pinned price `$0.00437011/BABY`: gross max `$0.5369`; safe target gross `$0.5315`; full ETH→Babylon→ETH CEX round-trip net ≈ `$0.3107` (dominated by Binance ETH withdrawal fee `0.00015 ETH = $0.2226`). Not a GO.
- `withdraw` broadcast success expected `BROADCAST_RESULT` with `code: 0`, tx hash/height; `unclaimed_unstaked_balance` falls by ~`X*rate`, hub sends `2*X*rate` ubbn to sender (own entitlement + stolen shared pool).
- Preflight with wrong chain / paused hub / changed code hash / zero unclaimed / low fee aborts before any signing.

## Abort conditions (enforced)

1. `BBN_RPC_URL` chain id must be `bbn-1`; `code_id` must be `142` and live wasm SHA-256 + `data_hash` must equal `a7d949...854b0`; otherwise abort.
2. `parameters.paused` must be `false`; staking denom must be `ubbn`; if hub migrated/upgraded by admin `bbn1txux…lch3h`, abort.
3. `unclaimed_unstaked_balance == 0` ⇒ abort (nothing to drain); `fee < gas_limit × 0.002 ubbn/gas` ⇒ abort.
4. `withdraw` aborts if `BATCH_ID` missing, no matching sender unstake request, block time < `request.time + 183600`, or not `released` and not yet eligible.
5. Broadcast aborts unless `CONFIRM_BROADCAST=YES`, `BBN_MNEMONIC` set, and `run.sh broadcast <step>` is used; dry-run/step commands never pass `--broadcast`.
6. No broadcast in this report/package was ever sent; all evidence is read-only LCD/RPC or local VM.

## Cross-chain funding & repatriation (ETH treasury)

**ETH → Babylon (primary, Binance CEX; raw fees from Binance public network API at 2026-12-22T00:41Z in `evidence/routes_prices_fees.json`):**
- Send ETH on Ethereum to Binance ETH deposit address (Ethereum transfer gas ~21k × 0.062 gwei ≈ $0.0019; Binance ETH deposit enabled, min dust; KYC required). Trade ETH/USDT→BABY spot (Binance taker ~0.1%).
- Withdraw **BABY** on **`BABY` (Babylon)** network: `withdrawFee = 0.01 BABY`, `withdrawMin = 10 BABY`, `minConfirm = 1`, deposit/withdraw enabled (`busy=false`). Our principal 122.85 BABY clears min 10 BABY. Network time: exchange processing + 1 Babylon block (~10 s) ≈ 5–15 min total; fixed cost ≈ `$0.0019 gas + $0.00054 trade fee + $0.000044 BABY withdrawal fee = $0.0025`; all-in funding ≈ `$0.5404` for $0.5369 gross.
- **Fallback DEX/IBC:** Babylon ↔ Osmosis IBC channel `channel-3` ↔ Osmosis `channel-101635` (client `07-tendermint-3` ↔ `07-tendermint-3470`); Osmosis PCL BABY pools live: #3535 `1,238.650893 BABY / 4.632577 allUSDC` (`0.2%` spread), #2921 `1,953.08 BABY / 4.80449 ATOM`, #2906 `193.25 BABY / 0.024818 OSMO` (very shallow; ~5–12% slippage for 123 BABY; do not use for size). Babylon ↔ Noble IBC `channel-1` ↔ Noble `channel-132` (USDC via CCTP) and Cosmos Hub `channel-0` also open. On Babylon, Tower DEX/BabyDEX (XYK/PCL) exists but no deep BABY pool verified; CEX is the economic route.
- **Gas-token acquisition:** the same BABY withdrawal supplies `ubbn` for gas (~0.0006 BABY for 3×300k gas at `0.002 ubbn/gas`); if arriving via IBC, swap a small amount of USDC to BABY on Osmosis/Tower before IBC.

**Babylon → ETH (reverse):**
- Send BABY from Babylon wallet to Binance `BABY` deposit address (deposit enabled, 1 confirmation; no deposit fee). Sell BABY/USDT→ETH (0.1%). Withdraw **ETH on Ethereum**: `withdrawFee = 0.00015 ETH (~$0.2226 at $1,483.86/ETH)`, `withdrawMin = 0.001 ETH (~$1.4839)`. **Blocker:** exploit proceeds after 245.7 BABY sell ≈ `$1.0738` < ETH min `$1.4839`; USDC on Ethereum min `3 USDC`, fee `0.7 USDC`, also above proceeds. A full withdrawal therefore requires combining with pre-existing exchange balance; otherwise use the IBC/Osmosis route (swap BABY→allUSDC in pool #3535, IBC Osmosis→Noble→Ethereum CCTP; shallow pool and bridge fees likely eat a large fraction of $1.07). Net full CEX round-trip with one ETH withdrawal fee: `$0.3107`; if holding proceeds on the exchange (no ETH withdrawal) `$0.5333`; if already holding BABY on Babylon and not repatriating `$0.5369`.

## Private mempool / front-running (non-EVM)

- **No private mempool exists on Babylon Genesis.** Cosmos SDK transactions are gossiped through validator mempools; there is no Flashbots-style private relay/bundle. `tx.cjs` broadcasts to the node set in `BBN_RPC_URL`; it does not expose a private-mempool option.
- **Mitigation:** sign offline, use your own/trusted validator RPC (not a public LCD) for the three txs, keep the pre-stake/unstake timing private (51 h lock dominates), submit the mature `WithdrawUnstakedForBatches` immediately at the earliest eligible block, and monitor `unstake_requests`. The duplicate withdraw is **sender-specific** (`UNSTAKE_WAIT_LIST[(sender,batch_id)]`), so a copycat cannot replay your exact tx; however any other user with a released batch can call their own duplicate withdraw first and drain `unclaimed_unstaked_balance` (rare: only one released batch setup costs 51 h and the pool is dust). Fallback if front-run: call the safe single-batch `WithdrawUnstaked {}` to recover your own principal.
- **Copycat/profitability:** any competitor needs 122.85 BABY principal, 51 h wait, and gets ≤$0.54 gross — economically irrational except as a grief; no public mempool observation changes the 2.125-day gate.

## Rollback / exit plan

- **Stake lands, Unstake fails:** you hold cBABY (CW20 claim on hub BABY; minter=hub); retry `Unstake` after fixing fee/gas. No instant redemption; only hub `Unstake` + 183,600 s wait recovers BABY (~$0.53 at risk to BABY price/hub upgrade).
- **Unstake lands, Withdraw fails:** after `request.time + 183,600 s`, call `{"withdraw_unstaked":{}}` (single-batch, non-buggy path) to recover own entitlement `X × applied_rate`; if another actor drained `unclaimed_unstaked_balance`, the duplicate call would revert (checked_sub) and the single withdraw returns principal. Fee/gas loss only.
- **Admin pause/migration/code-hash change:** abort immediately; do not sign; funds remain in hub state/cBABY until admin migration/withdraw path (admin `bbn1txux…lch3h` trusted).
- **If first tx lands but second fails:** do not re-broadcast `Stake` (would over-deposit); check cBABY balance and account sequence, then retry `Unstake`; if `WithdrawUnstakedForBatches` fails, retry after block time crosses cutoff or use safe single withdraw.

## Safety

No mnemonic/private key is in this folder or in `evidence/`. `BBN_MNEMONIC` is read only from env by `tx.cjs`; never run with shell history logging. No transaction was broadcast; evidence is read-only.
