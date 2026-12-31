# EX-88 — Roketo (legacy `roketodapp.near`) — NEAR mainnet

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:52:21Z / NEAR block 230537207 (hash `59DazUZGpX7t8sBjqiEHpHd3HWu4tsMPuGe9zB8ro8Uz`)
**Dossier:** `extractables/executable_now/EX-88-roketo-legacy-cross-token-deposit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`roketodapp.near`'s legacy `ft_on_transfer(Deposit)` credits the raw amount of any **listed** FT to an existing stream without checking that the calling token equals the stream's target token. A cheap MYRIA deposit inflates a DAI/REF/PARAS/DBIO stream and the receiver withdraws the **target token** from the legacy contract's pooled balance, with 10% commission retained per pass.

Live state at fresh pin 230537207 still has the exact 346,199-byte WASM (`sha256 95d16d…`, code hash `B5py5CH9…`), unchanged pooled FT balances (identical to the dossier snapshot), and the exact-WASM sandbox PoC re-run passed (deterministic DAI, 8/8 randomized, unlisted-FT negative control). Gas-aware optimum: 13 passes across DAI (3), REF (2), PARAS (4), DBIO (4), needing 4,090,415.9002 MYRIA.

**Expected net now ≈ $388.00** (`min_capital ≈ $61.98` = 0.04 ETH + $0.10 Ethereum gas; final 0.291069 ETH = $449.98 quote USD) within the $500 budget. No flashloan (NEAR has no atomic lender and the path is multi-block; capital is dust), no victim, no privileged role, no lock. **GO `executable_within_budget`.**

## 1. Dossier re-derivation against live state

**Fresh raw reads (all pinned to block 230537207 / hash `59DazUZGpX7t8sBjqiEHpHd3HWu4tsMPuGe9zB8ro8Uz`, timestamp 2026-12-24T21:52:21.573035Z; `evidence/block_pin.json`):**

- **Account/code** (`evidence/view_account_pin.json`, `evidence/view_code_pin.json`, `evidence/roketodapp_pin.wasm`): code hash `B5py5CH9c25f6rEXC2CmRtnunkN9BMXjtXbbuSoqcEFn`, 346,199 bytes, SHA-256 `95d16dbed1813397473483c97cfd06d3765ea5aae8da90c5ca72339fdf8a7ba5` — exact match to the dossier and to the WASM executed by the PoC (`sha256sum` of research artifact matches too). Native balance `941010422953138777140184859` yocto = 941.010422953138777140184859 NEAR.
- **Token status** (`evidence/get_status_pin.json`): 11 listed tokens (NEAR + 10 FTs), all `is_active: true`, FT `commission_percentage: 0.1`, FT `commission_on_create: "0"`, `operational_commission: "1000000000000000000000"` (0.001 NEAR), `dao_id: roketo.sputnik-dao.near`.
- **Pooled balances** (`evidence/ft_balances_metadata_pin.json`, `ft_balance_of(roketodapp.near)` per token at pin): all non-zero raw balances are **identical** to the dossier: DAI `6459178920365234113`, SKYWARD `20180000000000000`, REF `42578924547182931560`, OCT `3900023982812595141`, PARAS `1016066522640617652245184`, AURORA `71614190523838201`, SHRM `32174604605628640408`, DBIO `2665627351058614378307638`, MYRIA `55068150706150006315716137`, USDT.e `0`. Decimals from live `ft_metadata`: all 18 except USDT.e = 6 (zero balance, not a target).
- **Bug path in deployed code**: exact-WASM sandbox execution (`evidence/poc_legacy_cross_token_rerun.log`) proves `ft_transfer_call` with `msg={"Deposit":stream_id}` from a listed FT credits that raw amount to a stream whose `ticker`/token is a different listed FT (DAI). `start_stream` then `update_account` pays `gross - floor(gross/10)` of the target token from legacy pooled reserves. Native NEAR cannot be used: FT deposit on a NEAR stream panics (`deposit_ft is used only for fts, not NEAR stream`), and unlisted FTs are rejected (`token "unlisted.test.near" is not registered`) — negative controls in the same log.
- **Exact-WASM PoC re-run (`evidence/poc_legacy_cross_token_rerun.log`)**: `LEGACY_WASM_BYTES 346199 SHA256 95d16d…`; deterministic DAI: post-deposit stream balance `6459178920365234114`, attacker receiver gain `5813261028328710703` raw (5.813261028328710703 DAI), legacy DAI delta `-5813261028328710702`, source spent `6459178920365234113` raw MYRIA; randomized 8/8 passed; unlisted negative control rejected, stream balance unchanged.
- **Live state still vulnerable/reachable?** Yes. Any account can create an INITIALIZED stream (target FT, 1 raw seed), deposit a listed FT via `ft_transfer_call`, start it (owner), and call `update_account` (receiver). No pause, upgrade, allowlist, signature, or admin role exists on `roketodapp.near`; code hash is unchanged.
- **Difference table (dossier vs fresh live pin):**

| Claim | Dossier (pin ~230301466) | Fresh live pin 230537207 | Difference / correction |
|---|---|---|---|
| code hash / size / sha256 | `B5py…` / 346,199 / `95d16d…` | identical | none |
| native balance | 941.010422953138777140184859 NEAR | identical raw | none |
| all 10 FT balances | table in dossier | identical raw for every FT (USDT 0) | none |
| token count / status | 10 FTs + NEAR active, 10% | identical | none |
| all FTs 18 decimals | "All 10 listed FTs are 18 decimals" | USDT.e (`dac17f…bridge.near`) is **6 decimals** (balance 0); other 9 are 18 | Dossier minor error; USDT excluded (zero balance), no economic impact |
| DAI one-pass net | +$5.813 marked at $1, no exit cost | 5.813261 DAI payout; one-pass DAI/wNEAR CP exit 2.6448 wNEAR = ~$5.81; after gas ~$5.33 pre-bridge for DAI-only | Dossier ignored exit fee/slippage/gas; still profitable |
| total package profit | ~$395 with PARAS+DBIO using DefiLlama marks, <$0.001 MYRIA, "easy $8.02" including AURORA/SKYWARD/OCT | gas-aware optimum 13 passes across DAI/REF/PARAS/DBIO: gross exit 203.45923 wNEAR, source cost 25.59058 wNEAR, gas 0.46 NEAR → net pre-bridge 177.40865 wNEAR; final **net $388.00** after bridge spread + ETH gas | Dossier overstates by ignoring CP exit depth on PARAS/DBIO pools, gas, and bridge spread; AURORA/SKYWARD/OCT/SHRM total <$0.003 (not worth a pass) |
| source MYRIA price/cost | $0.0000130153 DefiLlama | live Coingecko $0.000016509; actual Ref pool 2448 CP acquisition cost for 4.0904M MYRIA = **25.59058 wNEAR** | Use live pool CP cost, not mark |
| 941 NEAR reachable? | no | no (WASM rejects FT->NEAR stream; native deposit only) | none |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → NEAR (live quote saved `evidence/bridge_quotes_1click.json`, fetched 2026-12-24T21:55Z):** NEAR Intents 1Click API (`https://1click.chaindefuser.com/v0/quote`), `EXACT_INPUT`, `nep141:eth.omft.near` → `nep141:wrap.near`: **0.04 ETH → 28.060152570719240352610878 wNEAR**, `amountInUsd $61.8804`, `amountOutUsd $61.4517`, `minAmountOut 27.779551045012047949084769 wNEAR` (1% slippage), `timeEstimate 45 s`, spread ≈ $0.43. Minimum: none enforced by 1Click; 0.04 ETH covers source MYRIA (25.5906 wNEAR) + 0.46 NEAR gas budget + buffer. Deposit is native ETH on Ethereum to the 1Click deposit address; Ethereum gas at pin `gasPrice 125,474,974 wei` (~0.125 gwei, block 26702960) → budget $0.10. Failure modes: quote expiry/refund to origin chain, solver delay, wrapped-asset mismatch. Fallbacks: 1Click ETH USDC → NEAR USDC quote (`500 USDC → 499.886619 NEAR USDC`, `minOut 494.887752`, ~45 s) then Ref swap to wNEAR; CEX NEAR deposit (Binance/Coinbase/Kraken, KYC ~minutes–hours).
- **NEAR → ETH (repatriation):** sell drained target FTs to wNEAR on Ref Finance pools (`evidence/ref_pools_relevant.json`, `evidence/ref_pool_onchain.json`): PARAS pool 377, DBIO pool 1371, DAI pool 2, REF pool 79. Exact live CP exit math at pinned reserves including pool fees gives **203.45922992502668 wNEAR** gross (PARAS 113.94382, DBIO 85.88902, DAI 2.93570, REF 0.69068). Then 1Click `nep141:wrap.near` → `nep141:eth.omft.near`: exact quote **205.468802221501911754866688 wNEAR → 0.291069198863987646 ETH** (`minAmountOut 0.288158506875347769`, `amountOutUsd $449.9767`, `withdrawFee 0.000035 ETH`, `timeEstimate 27 s`). Fallback: unwrap wNEAR→NEAR at `wrap.near` and send NEAR to CEX (KYC; sell NEAR, withdraw ETH/USDC; ~1–2 h + CEX fee ~$1–5); or bridge wNEAR→NEAR USDC then USDC→Ethereum USDC (quote in evidence). Always re-quote before sending.
- **Gas-token acquisition:** bridge delivers wNEAR; unwrap ~0.5–1 NEAR at `wrap.near` (`deposit`/`withdraw`, 1:1) for NEAR gas and 0.001 NEAR attached operational commission per start/update. Source MYRIA purchase happens via pool 2448 (`wNEAR → MYRIA`, 0.30% fee); target seed tokens (1 raw DAI/REF/PARAS/DBIO) require buying a tiny amount on the same pools (<$0.01).
- **Net repatriated value:** `initial 28.06015257 + net_before_bridge 177.40864965 = 205.46880222 wNEAR` → exact quote `0.291069198863987646 ETH` worth **$449.9767** (quote USD). Minus initial 0.04 ETH `$61.8804` minus Ethereum gas `$0.10` = **net profit $387.9963 ≈ $388.00** (spot ETH $1548.02 gives ~$450.58 final / ~$388.60 net; quote-consistent number used).

## 3. Private mempool / front-running

- **No private mempool on NEAR mainnet.** NEAR has no Flashbots-style bundle relay; transactions are public/gossiped and ordered by validators. Submission route: `near-api-js` `functionCall` directly to a dedicated RPC (`NEAR_RPC_URL`; own node or dedicated endpoint; broadcast wrapper `broadcast/run.sh`).
- **Mitigation:** (1) pre-fund MYRIA and target seed tokens before starting; (2) execute one target token at a time and withdraw immediately (each pass = 4 tx: create → deposit MYRIA → start_stream → update_account, ~1.5–2 s waits; total 13 passes ≈ 2–3 min); (3) use a direct/dedicated RPC, not an explorer or public relay; (4) the inflated stream's owner is our sender and its receiver is fixed to our receiver, so a copycat cannot redirect payout — it can only race to drain the same legacy pooled target token first; (5) check legacy balance before every pass and skip/abort if reduced.
- **Copycat worst case:** source MYRIA for all planned passes is 25.5906 wNEAR (~$56.22) plus gas/bridge ~$5.7; if all passes are raced, loss is bounded by the **$61.98 all-in capital** (no flashloan debt, no lock). Realistically a searcher must observe the public `ft_transfer_call(Deposit)` and complete its own create/start/update cycle before our next receipt; one-target-at-a-time and immediate withdrawal makes full theft unlikely.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (MYRIA or target FT): impossible on NEAR.** There is no Aave/Balancer/Uniswap/Euler or chain-native atomic FT flashloan market on NEAR mainnet; verified no such protocol addresses/contracts exist in this environment (NEAR is non-EVM; no flash-loan auction/atomic revert-unless-repaid primitive for arbitrary FTs). Moreover the exploit is inherently multi-transaction/multi-block: stream create → MYRIA deposit → `start_stream` → `update_account` after ≥1 block timestamp (`available = min(balance, tokens_per_tick * elapsed)`); an atomic single-tx repayment is impossible even if a lender existed. Exact source requirement: 4,090,415.9002 MYRIA = 25.59058 wNEAR; no provider, no fee, no repayment path.
2. **Acquisition-only flashloan:** infeasible for the same reasons — a loan to buy MYRIA (25.59 wNEAR value) cannot be repaid in the same tx because payout is in other FTs that must be sold afterwards and requires multiple blocks. Best non-atomic funding is the live 0.04 ETH → 28.060 wNEAR 1Click route above.
3. **LP/receipt/PT token flashloan:** not applicable — Roketo stream positions are internal contract state; no transferable stream/PT/receipt token exists to borrow.
4. **Flashloan + collateralized loop:** no NEAR lending market accepts Roketo streams as collateral; and own capital is only $61.98, so a collateralized loop adds cost with no benefit.
5. **Cross-chain / non-atomic substitute:** primary route 1Click 0.04 ETH → 28.060 wNEAR (45 s) → Ref pool 2448 swap ~25.6 wNEAR for 4.0904M MYRIA → 13 passes → Ref exits → 1Click wNEAR→ETH (27 s). Fallback CEX NEAR deposit + Ref swap, or 1Click USDC→NEAR USDC + Ref. Non-atomic because stream state transitions require separate receipts/blocks; fine because capital is under budget.
6. **Final determination:** **unnecessary (capital is dust: $61.98 all-in vs $500 budget) and atomic flashloan impossible (no NEAR lender + multi-block cycle).** `flashloan_feasible=false`, `flashloan_provider="none (NEAR has no atomic flashloan lender; multi-block stream cycle; capital $61.98 < $500 budget)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** 0.04 ETH = **$61.88** (1Click quote amountInUsd) + Ethereum deposit gas budget **$0.10** = **$61.98** (12.4% of $500 budget). Uses: 25.59058 wNEAR for 4,090,415.9002 MYRIA source, 0.46 NEAR modeled gas/commission, residual ~2.0 wNEAR buffer (included in final treasury). True economic minimum without buffer is ~0.039 ETH (~$60), so $61.98 is a safe package minimum. Smaller slice: DAI-only one shot (6.459 MYRIA ≈ $0.0001 + ~0.22 NEAR gas ≈ $0.48) fits easily but bridge/ETH fixed costs dominate; full run is far better.
- **Loopability:** **yes, finite.** Binding constraints: (a) each pass leaves exactly floor((B+1)/10) in legacy (10% commission), geometric `0.1^n` decay; (b) marginal per-pass cost = ~0.02 NEAR gas/commission (0.001 NEAR attached ×2 + ~150 Tgas at block gas_price 1e8 yocto/gas, conservative); (c) Ref CP exit price impact on PARAS/DBIO pools and source MYRIA pool 2448 CP cost.
- **Optimal loops (13 total), incremental net per pass after 0.02 NEAR cost (from `evidence/economics_calculations.json`):**
  - DAI 3 passes: pass 1 +2.625 wNEAR, pass 2 +0.244 wNEAR, pass 3 +0.0064 wNEAR; pass 4 < $0 → stop at 3.
  - REF 2 passes: pass 1 +0.6076 wNEAR, pass 2 +0.0428 wNEAR; pass 3 negative → stop at 2.
  - PARAS 4 passes: +97.488, +8.587, +0.830, +0.065 wNEAR; pass 5 negative → stop at 4.
  - DBIO 4 passes: +61.596, +5.318, +0.506, +0.033 wNEAR; pass 5 negative → stop at 4.
  - Stop condition: stop adding passes for a target when marginal exit wNEAR < marginal MYRIA source cost + 0.02 NEAR gas/completion; abort a pass if legacy target balance unexpectedly dropped (copycat). Dust targets SKYWARD/OCT/AURORA/SHRM are skipped entirely (whole-pool value <$0.003 vs one pass ≥$0.02).
  - Cumulative: total exit 203.45923 wNEAR; source cost 25.59058 wNEAR; gas 0.46 NEAR; **net 177.40865 wNEAR before bridge**; one-shot-all (8 targets) would be lower net 161.76 wNEAR; DAI-only one-shot 2.4248 wNEAR.

## 6. Maximum profit and siblings

- **Live-liquidity-capped maximum at pin:** **$388.00 net now** (13 passes; arithmetic above). Capped by legacy pooled FT balances, Ref CP exit depth on PARAS/DBIO (selling ~1.016M PARAS / 2.665M DBIO moves pools ~11–12%), source pool 2448 CP cost (4.09M MYRIA of 125.2M reserve), and 1Click bridge spread. No further loops add positive EV; $0 of oracle/mark value beyond realizable CP exit is counted.
- **Sibling table:**

| Target | Chain | Address / pool | TVL / liquidity (live pin) | Est. extractable | Status | Evidence |
|---|---|---|---:|---|---|---|
| Roketo legacy `roketodapp.near` (this bug) | NEAR | `roketodapp.near`, code `B5py…` (346,199 B) | 941.01 NEAR + pooled FTs; PARAS exit pool $4,522, DBIO $3,727, DAI $98,810, REF $158,084 | **$388.00 net now** | **AFFECTED — primary** | `evidence/ft_balances_metadata_pin.json`, `ref_pool_onchain.json`, `economics_calculations.json` |
| Roketo V2 streaming | NEAR | `streaming.r-v2.near`, code `HvDNKz1p…` (586,817 B, sha256 `fb5cc206…`) | ~76 NEAR + FTs (dossier recon) | $0 via this bug | **NOT AFFECTED** — V2 `deposit_op` enforces `stream.token_account_id == token_account_id` (`InvalidToken`); source commit `7d6fcb8d` | `evidence/siblings_and_overlap.json`; dossier recon source |
| Roketo V2 finance | NEAR | `finance.r-v2.near`, code `GTLZYw6x…` (127,255 B, sha256 `e59e85da…`) | ~145 NEAR + FTs | $0 | **NOT AFFECTED** — token equality check in source `63440032` | same |
| Roketo NFT vault | NEAR | `vault-roketo.near`, code `ChesXP43…` (221,224 B, sha256 `adda9c0a…`) | ~10.3 NEAR | $0 | **NOT AFFECTED** — deployed v0.2.0 calls replenishers with 0 deposit | same |
| Roketo DAO | NEAR | `roketo.sputnik-dao.near`, code `8RMeZ5cX…` (469,723 B) | ~7 NEAR | $0 | UNRELATED DAO | `view_account` in siblings evidence |
| Same singleton — other target FTs | NEAR | DAI/REF/PARAS/DBIO listed | pooled raw as above | included in $388.00 | AFFECTED (same contract) | `ft_balances_metadata_pin.json` |
| Same singleton — native NEAR / USDT / MYRIA / dust | NEAR | 941.01 NEAR / 0 USDT / 55.07M MYRIA | — | $0 | NOT REACHABLE or negative EV | WASM negative controls; dust gas math above |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has exactly one Roketo row (EX-88); `extractables/` has only the EX-88 dossier; no prior EX-01…EX-83 report mentions Roketo; grep found only EX-88 dossier/README and unrelated sibling checks in other chain reports. **No duplicate/sibling EX.** Total cap = pooled FT raw balances + Ref exit depth (native NEAR and MYRIA-target excluded).

## 7. Timing, locks and maturity

- **No lock/maturity.** Gate = none: any NEAR account can call `ft_transfer_call` with a listed FT and create/deposit to a stream; owner starts; receiver calls `update_account` (permissionless; pays stored receiver = our account). No victim or privileged role. NEAR block time ~1 s; between `start_stream` and `update_account` need ≥1 block timestamp tick (`tokens_per_tick=1e18`, so `min(balance, tokens_per_tick*elapsed)` equals full balance once elapsed ≥1 ns). Script uses 2 s wait start→update.
- **Execution calendar:** T0 (now) acquire 0.04 ETH→wNEAR (1Click ~45 s) + swap wNEAR→4.0904M MYRIA via Ref pool 2448 (~10 s) + buy tiny target seeds (~10 s); T0+~2 min run 13 passes sequentially (~4 tx/pass × ~1.5–2 s waits ≈ 2–3 min); T0+~6 min swap 4 target tokens to wNEAR on Ref (4 swaps, ~10–20 s); T0+~10 min 1Click wNEAR→ETH (~27 s) + Ethereum settle; T0+~12 min funds in Ethereum treasury. No maturity date; can stop after any pass.
- **Can gate be manufactured?** No gate needed; only public capital. If legacy balance changes before a pass, script checks live balance and aborts/skips; already-drained tokens remain in receiver.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract — legacy WASM unaudited/closed source; hidden guard/state blocks some targets | L | M | Exact on-chain WASM hash verified (`95d16d…`); sandbox PoC deterministic + 8/8 randomized; dry-run preflight checks code hash each run; test DAI pass first before full plan | Low; lose gas + source slice (~$56 max) |
| Token behavior — nonstandard listed FT (fee/rebase/pause) for a target | L | M | Use canonical listed FTs DAI/REF/PARAS/DBIO; script checks decimals=18, balance>0, payout; skip anomalous target | Low; isolated target |
| Market — PARAS/DBIO price or Ref pool moves during exit (modeled CP impact already included) | M | M | Live CP exit math at pinned reserves incl. pool fees; sell promptly, 2% `min_out`; split exits across pools/time if needed; base case $388 stays >$300 even at −25% | M |
| Execution — RPC timeout/rate-limit, tx failure after MYRIA deposit | M | L | Dedicated RPC, retries, one pass at a time; stream remains owned by sender and can be started/withdrawn; budget 0.46–2 NEAR | Low; hit ≤ gas budget |
| MEV / copycat — public NEAR ordering; searcher drains same legacy pool first | M | L | One target at a time, immediate withdraw; payout fixed to our receiver; pre-check legacy balance before each pass; loss bounded to $61.98 capital | Low–Medium |
| Bridge — 1Click solver/quote delay or refund; wrapped-asset mismatch | L | M | Small size (~$62 in, ~$450 out); live exact quotes saved; re-quote before send; fallback CEX NEAR/ETH and 1Click USDC route | Medium if bridge down; refunds to origin chain |
| Regulatory/legal — sanctions/KYC fallback, exploit characterization | L | M | Non-custodial 1Click primary; CEX only with KYC; permissionless on-chain recovery of contract bug; no victim | Low |
| Counterparty/admin — Roketo DAO/full-access keys migrate, pause or drain legacy contract | M | M | Execute promptly (~12 min); abort if code hash/balances change; no lock so stop anytime | Medium; loss bounded to spent source/gas |
| Oracle/price — none used | L | L | Live Ref pool CP reads only | Low |
| Gas token — need NEAR for attached 0.001 commission + gas | L | L | Unwrap ~0.5–1 NEAR from bridged wNEAR before passes; keep receiver ~0.1 NEAR | Low |
| Worst-case loss (all-in) | — | — | Copycat drains pool or exit fails: max loss = 0.04 ETH deposit + ETH gas = **$61.98**; no flashloan debt, no borrowed funds, no lock | **$61.98 max** |

## 9. Execution package

Files in `broadcast/`: `README.md`, `run.sh`, `exploit.mjs`, `package.json`, `exit_plan.json`.

- `exploit.mjs --dry-run` (default via `run.sh`) does live read-only preflight: reads `roketodapp.near` account/code, verifies code hash and WASM sha256, reads `get_status`, checks 4 target tokens active/18 decimals/non-zero balances, computes planned source MYRIA raw `4090415900185450292578763`. **Never loads keys, signs, or sends in dry-run.**
- `exploit.mjs --broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_LIVE_NEAR_TXS` plus `NEAR_SENDER_ACCOUNT`, `NEAR_RECEIVER_ACCOUNT`, `NEAR_SENDER_PRIVATE_KEY`, `NEAR_RECEIVER_PRIVATE_KEY` from env; uses `near-api-js@5.1.1` `Account.functionCall` for `ft_transfer_call` (Create/Deposit), `start_stream`, `update_account`; prints only pass results, never keys or key-bearing RPC URLs.
- **Commands:** `cd broadcast && ./run.sh --dry-run`; acquire MYRIA on Ref pool 2448 and tiny target seeds; `npm install --no-save` (optional signing dep); export env; `CONFIRM_BROADCAST=YES_I_UNDERSTAND_LIVE_NEAR_TXS ./run.sh --broadcast`; then exit per `exit_plan.json` and bridge wNEAR→ETH via 1Click.
- **Preflight/abort:** code hash/WASM mismatch; missing/inactive token; zero legacy balance; sender MYRIA shortfall; sender lacks 1 raw target seed; sender==receiver; wrong confirmation env. During broadcast stop if any tx fails or legacy balance unexpectedly changes.
- **Simulation evidence:** `evidence/poc_legacy_cross_token_rerun.log` (exact-WASM sandbox), `evidence/broadcast_dryrun.log` (fresh dry-run at block 230540054, code verified, planned raw matches), `evidence/economics_calculations.json`.
- **Private-mempool command:** none exists on NEAR; direct dedicated RPC via `./run.sh --broadcast`; see §3.
- **Rollback/exit:** if a pass fails after MYRIA deposit, the stream remains owned by sender and can be started/withdrawn by receiver; if later passes fail, already-drained tokens remain in receiver and are sold per `exit_plan.json`; do not retry depleted targets; withdraw remaining NEAR/wNEAR from hot accounts after exit.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** The bug is live and reproduced against the exact on-chain WASM at fresh block 230537207; all pooled FT balances are unchanged; no gate, victim, privileged role, or lock. **Expected net now $388.00** on **minimum capital $61.98** (≤$500). Flashloan is unnecessary and unavailable on NEAR (capital dust + multi-block action); no private mempool exists on NEAR but payout direction is fixed to our receiver and worst-case loss is bounded to the $61.98 capital. `loops=13` (4 target tokens, gas-aware optimum; binding constraints = 10% commission geometric decay, per-pass gas/commission, PARAS/DBIO Ref exit depth, MYRIA source pool CP cost), `maturity_days=0`. Residual caveats: legacy WASM is closed-source (confidence rests on exact-WASM sandbox + live state); exit proceeds depend on live Ref pool depth (modeled at pinned reserves, 2% min_out included in plan); 1Click quotes are short-lived (re-quote); dust targets excluded.

## 11. Evidence index

- `evidence/block_pin.json` — fresh NEAR block 230537207 raw header (hash `59DazUZG…`, timestamp 2026-12-24T21:52:21.573035Z, gas_price 1e8).
- `evidence/view_account_pin.json`, `evidence/view_code_pin.json`, `evidence/roketodapp_pin.wasm` — live account/code/sha256 (346,199 B, `95d16d…`).
- `evidence/get_status_pin.json` — live token list/commission/DAO raw response.
- `evidence/ft_balances_metadata_pin.json` — pinned `ft_balance_of(roketodapp.near)` + `ft_metadata` raw for all 10 listed FTs.
- `evidence/poc_legacy_cross_token_rerun.log` — fresh exact-WASM sandbox rerun (deterministic DAI, 8/8 randomized, unlisted negative control).
- `evidence/ref_pools_relevant.json`, `evidence/ref_pool_onchain.json` — live Ref pool list + pinned on-chain `get_pool` reserves for DAI/REF/PARAS/DBIO/SKYWARD/OCT/AURORA/SHRM/MYRIA.
- `evidence/defillama_prices.json`, `evidence/ethereum_gas_snapshot.json` — live prices and Ethereum gas snapshot.
- `evidence/bridge_quotes_1click.json` — raw 1Click quotes: 0.04 ETH→wNEAR, 200/204/206 wNEAR→ETH, exact 205.468802 wNEAR→ETH, ETH USDC→NEAR USDC.
- `evidence/economics_calculations.json` — full exact payout/CP exit/source cost/gas/bridge arithmetic.
- `evidence/broadcast_dryrun.log` — fresh `--dry-run` output.
- `evidence/siblings_and_overlap.json` — live V2/vault/DAO code hashes and overlap check.
- **UNVERIFIED blockers:** none blocking GO. Minor: per-pass NEAR network gas not directly metered on mainnet (conservative 0.02 NEAR/pass + 0.20 NEAR base model; actual likely lower); 1Click quotes are live snapshots and change; large Ref sale slippage beyond modeled CP if liquidity removed. No key-bearing URLs or secrets in files.
