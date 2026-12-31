# EX-286 — NEKO — NEAR

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T02:20Z / NEAR block **231,295,805** (hash `Go6xuft9iGjNtYXztbTHg5RQiJRaTqaMySG7C6M7LJcQ`), dry-run recheck block 231,310,486
**Dossier:** `extractables/executable_now/EX-286-neko-legacy-nft-stake.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and still live in exact deployed WASM. `stake.nekotoken.near` (code hash
`HnTWHtb…8RyHJ`) and legacy `ft.nekotoken.near` (code hash `D154D3…LxS`) still hold
**844 + 195 = 1,039 GFF NFTs** at fresh block 231,295,805, with the same unauthenticated
public `set_nft_id` / direct `nft_on_transfer` / direct `nft_on_approve` paths. A local
near-sandbox rerun on 2026-12-30 (exact WASM + pinned state) passed 20/20 assertions and moved
GFF 1203/1204/220 to `alice.near` with no role or admin key. **However, the stolen asset has
no observable exit market:** there are asks only (Tradeport 19 active asks from 5 NEAR,
Apollo42 10 asks from 10.8 NEAR, FewAndFar 17 stale 2022–2023 asks with zero bids), Apollo42
has zero GFF offers, and the latest 100 GFF transfers (2026-10-03 to 2026-12-27) contain zero
marketplace sales (only unstakes, direct transfers and Intents bridge transfers). There is no
DEX pair. Nominal ask-floor inventory is ~$11,662, but **realizable value now is $0**.
Exploit gas is dust (~39.62 NEAR ≈ **$90.95** conservative for all 1,039, under the $500
budget), so the sole blocker is exit liquidity. **NO-GO (`no_go`)**; expected net now **$0**,
max realizable **$0**.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** NEKO legacy GFF NFT staking on NEAR mainnet (NEP-171/NEP-141).
- **Fresh pin:** NEAR block **231,295,805**, hash `Go6xuft9iGjNtYXztbTHg5RQiJRaTqaMySG7C6M7LJcQ`,
  timestamp `1798594318.500091833s` (2026-12-30), gas price `100,000,000` yoctoNEAR/gas
  (`evidence/live_state_fresh.json`). Dossier pin was block 231,029,815 (hash `A3gWx…3VK7`);
  chain advanced 265,990 blocks (~2 days) with identical custody state.
- **Deployed code hashes verified live** (`view_account` at fresh pin):
  - `stake.nekotoken.near` `HnTWHtbxtZkqASmA5skrFT7KTYrcycxF12pQqVQ8RyHJ` (299,063-byte WASM;
    local SHA-256 base58 equals live hash).
  - `ft.nekotoken.near` `D154D3CayBtfxtarvoKap7BsLVVGaeGkMxDg9gafLxS` (423,336-byte WASM; match).
  - `nft.goodfortunefelines.near` `djpJTx8aHWrQxU6jFrMKda8Z4dGpQvxAcyfNkoVUkST` (345,953 bytes; match).
  - `ftv2.nekotoken.near` `7HNYHZyfUPbCAoKDpjV8zBJyZLcKkE5FBzYo3J98cUo9`, `cookie.nekotoken.near`
    `9eZeB8Mvt9xpRUWLdSL8TbdSFux3AJhqvEv1sVzRYquH`.
- **The bug path in deployed code:**
  1. `stake.nekotoken.near.set_nft_id(account_id)` is a public method with no owner check
     (WASM strings: `set_nft_id`, `get_nft_id`, `nft_on_transfer`, `nft_unstake`).
  2. Direct call `nft_on_transfer({sender_id, previous_owner_id, token_id, msg})` trusts the
     caller because stored `nft_id` was rewritten to attacker; it overwrites
     `StakeRecord.owner_id` without checking the actual GFF owner/approval or that a transfer
     occurred. `get_nft_id()` on both legacy contracts is currently
     `nft.goodfortunefelines.near`.
  3. Restoring `set_nft_id(nft.goodfortunefelines.near)` then calling `nft_unstake(token_id)`
     with 1 yoctoNEAR makes the staking contract (actual GFF owner) call
     `nft_transfer` and move the NFT to the attacker.
  4. Legacy `ft.nekotoken.near.nft_on_approve({owner_id, token_id, approval_id, msg})` is
     directly callable by any account without a real GFF approval; it overwrites the old-ft
     stake record owner, and `nft_unstake(token_id)` then transfers the GFF from
     `ft.nekotoken.near`.
- **Live state ledger:**
  - GFF `nft_supply_for_owner(stake.nekotoken.near)` = **844**; `nft_supply_for_owner(ft.nekotoken.near)`
    = **195**; `get_all_nft_staked_total` = 844 (stake) and **198** records (old ft).
  - Token 1203 owner `stake.nekotoken.near`, stake record owner
    `d7f724001050dae5672054ed73effaebb2b410383b9ff7283f24e733ab138e87`.
  - Token 1204 owner `stake.nekotoken.near`; token 220 owner `ft.nekotoken.near`, old-ft
    record 220 owner `softmoney.near`.
  - NEKO (ftv2) balances: stake = `7,010,367.034546621`, old ft = `8,979,120.0`, cookie =
    `8,471.44572071042`.
  - Local exact-WASM sandbox rerun (`evidence/poc_rerun_result_2026-12-30.json`,
    `evidence/poc_rerun.log`) executed the same 4-step sequence for 1203/1204 and 3-step
    sequence for 220 with fresh `alice.near`; **20/20 assertions PASS**; no mainnet tx.
- **Dossier reconciliation table:**

| Claim | Dossier (block 231,029,815) | Live (block 231,295,805 / 231,310,486) | Difference |
|---|---|---:|---|
| GFF in stake custody | 844 | 844 | unchanged |
| GFF in old-ft custody | 195 (198 records) | 195 (198 records) | unchanged |
| stake/old-ft NEKO | 7,010,367.034546621 / 8,979,120 | same raw balances | unchanged |
| Code hashes | 3 hashes | same 3 hashes, WASM match | unchanged |
| Token 1203/1204/220 owners | stake/stake/ft | same | unchanged |
| Exit value | scenarios 0.1 N / 1 N / 31.2 N | asks 5–200 N, zero bids/offers, zero recent sales | dossier omitted live exit check; realizable $0, not $131–$68,363 |
| Gas estimate | 41.56 N (4 tx/NFT ×100 TGas) | 39.6225 N at 100 TGas/call (844×4 + 195×3 + 0.0125 storage) | close; gas dust |
| Historical 31.2 N floor | quoted 2022 collector article | not a live mark; Tradeport min ask 5 N, no bids | stale mark; do not use |
| "20/20 assertions" (index says 18 in §4) | text inconsistency | rerun has 20 assertions all true | dossier §4 says 18, JSON has 20; minor |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → NEAR (fund gas):** Primary route is CEX: sell ETH → withdraw native NEAR to the
  attacker's NEAR account (Kraken/Coinbase/Binance; KYC required; ~5–30 min; withdrawal fee
  and minimum UNVERIFIED at quote time). Fallback: NEAR Intents/1Click or a bridged NEAR
  asset route (contract/fee/quote **UNVERIFIED**; no private key or transaction used here).
  Gas-token acquisition: NEAR is the native gas token; only ~0.04–0.4 NEAR (~$0.09–$0.90)
  is needed for the entire 1,039-NFT sweep at 100–200 TGas/action.
- **NEAR → ETH (repatriate any proceeds):** Since the stolen asset is GFF and there is no
  DEX pair, the only theoretical repatriation would be an OTC buyer paying NEAR/USDC, then
  CEX NEAR→ETH withdrawal (fixed fee ~$0.3–$1, UNVERIFIED) or NEAR Intents swap to an
  Ethereum asset (quote **UNVERIFIED**). For the 15.99M NEKO legacy reserve (nominal $78.32)
  there is no verified DEX/bridge exit; do not count it.
- **Economic effect:** bridge/CEX fixed costs ($1–5 round trip) are small relative to gas
  dust, but there is **no observable NFT exit** to repatriate. Nominal ask-floor inventory
  (1,039 × 5 N × $2.2449 = $11,662) is not cash and cannot be realized at that mark.
- **Fallback ranking:** CEX (simple, KYC, fixed fee) > Intents/bridge (unverified quote,
  smart-contract/counterparty risk) > OTC GFF sale (unverified buyer/price/time). None makes
  GFF liquid now.

## 3. Private mempool / front-running

- NEAR has **no public mempool in the EVM sense and no private relay/builder (no Flashbots
  Protect, MEV Blocker, bloXroute, etc.)**. Transactions are submitted via JSON-RPC directly
  to block producers; `broadcast_tx_commit` waits for final status.
- **Exposure:** the exploit calls are public and permissionless. Any watcher can copy
  `set_nft_id(attacker)` / `nft_on_transfer` / `nft_unstake` for remaining tokens the moment
  they see the first transaction or the dossier. The attacker cannot hide `set_nft_id`
  (must be a public call) and cannot use a private bundle; the race is real.
- **Mitigation:** use a private/own NEAR RPC endpoint, pre-sign all transactions before
  sending, minimize inter-tx latency, process tokens in a tight loop, and check `get_nft_id`
  before each batch. No guarantee of inclusion; copycat/owner unstake race is a high-likelihood
  risk. Copycat cannot take already-transferred NFTs, but can pre-empt remaining custody.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** Not applicable/ unnecessary. The exploit requires
   **no principal asset** — only NEAR gas (~0.01–0.02 NEAR per call at 100–200 TGas; full
   1,039-NFT sweep ~39.62–79.23 NEAR ≈ $89–$178) and 0.0125 NEAR storage deposit for old-ft.
   NEAR has no Aave/Balancer-style same-transaction flashloan for native NEAR anyway; the
   attack is a sequence of signed NEAR transactions, not a single EVM-style atomic tx.
2. **Acquisition-only flashloan:** N/A — no token/position must be acquired; attacker does
   not need GFF or NEKO upfront. Only gas dust is needed (under $500).
3. **LP/receipt/PT token flashloan:** N/A — GFF is an NFT, no lending/LP/receipt market
   exists; NEKO itself is not required.
4. **Flashloan + collateralized loop:** N/A — no collateral or leverage needed; there is
   nothing to loop. (Staking rewards from overwritten records are rate-limited and paid
   ~0.0037 NEKO in exploratory test; not a way to fund the attack.)
5. **Cross-chain / non-atomic substitute:** Attack is inherently multi-transaction/sequential
   because NEAR state writes (`set_nft_id`, stake record) must land across calls and
   `nft_unstake` cross-contract call occurs after restoration. Best non-atomic funding is a
   small CEX/Intents NEAR gas top-up (~$90 conservative for all tokens; ~$0.3 for one token
   pair). There is no atomic guarantee and no flashloan needed.
6. **Final determination:** `flashloan_feasible = false`, provider = none/unnecessary
   (capital is gas dust under budget; no principal), fee = $0. The blocker is exit liquidity,
   not funding. Proof: exact gas arithmetic in `evidence/calculations.json`; dry-run preflight
   shows 7 actions/0.14 NEAR at 200 TGas cap for one token from each contract.

## 5. Minimum capital and loopability

- **All-in minimum:** gas 39.6225 NEAR for all 1,039 NFTs at conservative 100 TGas/call
  (33.76 + 5.85 + 0.0125 storage), plus ~0.1 NEAR account/key buffer and ~$2 CEX/bridge
  top-up fee = **$90.95** (`evidence/calculations.json`). At 200 TGas/call it is ~79.2 NEAR
  (~$177.8), still under the **$500** budget. For a single sample token pair it is ~0.14 NEAR
  (~$0.31). No lock, no collateral, no flashloan fee.
- **Loopability:** `loopable=false`, `loops=0`. Custody is a finite stock (844 + 195 = 1,039
  NFTs) and each token is one-shot; there is no repeatable yield stream. Stolen tokens can be
  processed in a batch, but after custody is emptied the only endpoint is an illiquid sale, not
  a loop. The binding constraint is **exit demand**, not capital, tokens or time.
- If a buyer existed at the 5 N ask floor, selling 1,039 would nominally yield ~5,195 NEAR
  (~$11,662) before demand impact; but zero bids/sales means expected net now $0 and
  worst-case loss is the gas spent if the attempt is executed and nothing sells (~$90 for all
  tokens; ~$0.3 per sample pair).

## 6. Maximum profit and siblings

- **Live exit scan (2026-12-30):**
  - **Tradeport** (`market.tradeport.near`): 19 active GFF listings, prices from **5.0 NEAR**
    to 200 NEAR; `get_market_data` returns `bids: null`; `get_supply_by_owner_id(stake)=0`.
  - **Apollo42** (`apollo42.near`): 10 active GFF listings, lowest **10.8 NEAR**; state
    prefix 6 (offers) has 84 offer keys total and **0 for nft.goodfortunefelines.near**.
  - **FewAndFar** (`market.fewandfar.near`): **17** sales for GFF, all created 2022-2023,
    asks 20–54 NEAR, every `bids: {}`; no live demand.
  - **Recent transfers** (NearBlocks latest 100 GFF events, block 218,368,592–230,771,022 =
    2026-10-03 to 2026-12-27): 0 marketplace sales; 6 non-staking transfers are direct
    `nft_transfer` or `nft_transfer_call` to `intents.near` / intents `nft_withdraw`.
  - **DEX/liquidity:** no GFF DEX pair. `token_acquirable=true` only in the sense NEAR gas is
    acquirable; GFF itself is not sold into a DEX.
  - **Realizable value:** **$0**. Nominal inventory at 5 N ask floor: 1,039 × 5 × $2.2449 =
    **$11,662** (not cash); at historical 31.2 N article quote = $72,766 (stale, not a mark).
  - **NEKO reserves:** 15,989,487.034546621 NEKO × $4.8984e-6 = **$78.32** nominal; no
    unprivileged bulk withdrawal found (only small rate-limited claim reward), and no
    verified DEX exit; excluded from realizable value.
- **Maximum extractable at current state:** **$0** (no exits); the exploit itself is capped
  only by custody 1,039 NFTs and gas, but conversion to cash fails.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| stake.nekotoken.near + ft.nekotoken.near (primary) | NEAR | both | 1,039 GFF custody; asks 5–200 N, no bids | $0 realizable ($11,662 nominal ask mark) | vulnerable; NO-GO on exit; `evidence/live_state_fresh.json`, `calculations.json` |
| nekonftstaking.near | NEAR | `nekonftstaking.near` (code `2PGJxJP1…Qtuz`) | 12 GFF; 2,633,314 NEAR account balance | $0 | newer staking contract exports only `nft_on_transfer`/`on_reconcile`/`unstake` etc., no public `set_nft_id`/direct `nft_on_approve`; excluded |
| cookie.nekotoken.near | NEAR | `cookie.nekotoken.near` | 255,818,364 NEKO staked; 8,471 NEKO balance | $0 | modern staking; no exchange-rate exploit in dossier; out of scope |
| factory.nekotoken.near | NEAR | `factory.nekotoken.near` | no NEKO/GFF value | $0 | no value custody |
| ff.nekotoken.near | NEAR | `ff.nekotoken.near` | separate Freaky Felines collection | $0 | not GFF staking custody |
| Other chains | — | — | none | $0 | NEKO/GFF family is NEAR-only (addresses/neko.json; DefiLlama adapter) |

- **Overlap/duplicates:** `pocs/INDEX.csv` matches only EX-286 for NEKO/GFF. Prior reports
  mention NEKO only in EX-154 as an unrelated unpriced spam token; no duplicate dossier or
  duplicate GO. No sibling worth a second EX.
- **Arithmetic:** gas 844×4×0.01 + 195×3×0.01 + 0.0125 = 39.6225 N; × $2.244885384 =
  $88.948; + $2 buffer = $90.95. Nominal 1,039×5 N×$2.244885384 = $11,662.18. NEKO nominal
  (7,010,367.034546621+8,979,120)×4.898439375913273e-6 = $78.3235.

## 7. Timing, locks and maturity

- **Gate:** none for the bug — public methods and custody are live at fresh block
  231,295,805 and rechecked at dry-run block 231,310,486. No oracle/epoch/admin wait.
- **Binding practical gate:** exit demand (a buyer/bid) and competition. There is no scheduled
  maturity; a buyer may never appear. Not a time-accruing stream: finite one-shot theft, no
  epoch/emission to wait for. `maturity_days=0`, `maturity_date=""`.
- **Dated calendar (if a bid appears):** T0 (now, 2026-12-30) fund ~40 NEAR gas via CEX/Intents
  (~5–30 min) → pre-sign and submit `set_nft_id`/`nft_on_transfer`/`set_nft_id`/`nft_unstake`
  sequences for occupied tokens (~seconds–minutes; race with copycats/owners) → list/accept bid
  on Tradeport/Apollo42/FewAndFar (>24 h unpredictable; no buyer now) → NEAR→ETH via CEX or
  Intents (minutes–hours). Steps after the gas top-up are atomic per token, but the sale is
  not guaranteed.
- **Shorten/bypass:** batching calls in fewer transactions reduces gas/latency (same per-call
  gas limit, less tx overhead); cannot manufacture a buyer or bypass the public race. Smaller
  slice (e.g., 1 NFT) reduces gas to ~$0.3 but does not create demand.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: deployed code upgraded/fixed or path blocked by pause | L | H | Code hashes match exact WASM at fresh pin; no pause found; dry-run preflight aborts on hash/custody drift | Residual admin upgrade/key risk on NEAR accounts (owner keys) is possible but not observed |
| Smart contract: sequence reverts or record already overwritten | M | M | Preflight checks `nft_token` owner and record; each token independent; test on 1203/1204/220 PASS | Partial batch can leave some tokens with overwritten record but still in custody |
| Market/exit: no bid, no sale, ask-only market; 1,039 units flood thin market | H | H | Verified live: asks only, zero GFF offers on Apollo, 17 stale FewAndFar asks, 0 recent sales; expected value $0; do not execute | Could remain unsold indefinitely; nominal mark worthless |
| MEV/copycat: public `set_nft_id` and callbacks can be copied/front-run | H | M | Private/own RPC, pre-sign, fast batch, per-token checks; cannot fully hide | Copycat/owners may unstake first; race loss |
| Execution: RPC/nonce/key/broadcast mistake; key handling | L | M | Borsh/ed25519 self-test PASS; env-only keys; preflight; dry-run default; `CONFIRM_BROADCAST` gate; `submit.sh` refuses without env | Gas dust loss only (~$90 max all tokens; ~$0.3 sample) |
| Bridge/exit: ETH↔NEAR CEX/bridge fees, KYC, or no bridge route | M | L | CEX fallback (Kraken/Coinbase/Binance) + Intents bridge fallback; gas needs tiny NEAR; no bridge used here | Fixed fees small vs $0 exit; KYC/regional restriction possible |
| Regulatory/legal: unauthorized NFT transfer, CEX KYC/sanctions, tax | M | M | Read-only analysis; no broadcast/sign/transfer done; user decides jurisdiction; stolen-NFT provenance risk | Legal/regulatory risk if executed; could freeze CEX funds |
| Counterparty/admin: owner/team unstake or migrate custody; marketplace delisting | M | H | Current custody confirmed; monitor supply; no admin dependency for exploit path | Team/owners can sweep custody or pause markets; race risk |
| Token behavior: NEKO/NFT metadata/royalty quirks | L | L | GFF standard NEP-171; royalties internal; NEKO not needed | None material |
| Worst-case loss including gas/bridge | M | M | If executed and nothing sells: ~$90 all-token gas + ~$2 CEX top-up; single pair ~$0.3; no principal/flashloan/collateral | Do not execute; loss is bounded but no upside |

- Worst-case loss: **~$90–$180** gas/bridge for a full sweep (or ~$0.3–$0.5 for one token
  pair) with **$0** recoverable if no buyer; no principal or collateral is locked.
- Confidence: **MEDIUM** — code/exploit/custody state is HIGH confidence, but the external
  NFT demand and Tradeport offer enumeration (state >9 MB, not fully enumerable via public
  view_state) remain unverified; verdict is NO-GO because no observable bid/sale exists.

## 9. Execution package

- `broadcast/near_exploit.js` — self-contained Node.js (no npm deps, no keys in file):
  read-only RPC preflight, exact code-hash/custody checks, builds Borsh-serialized NEAR
  transactions and ed25519 signatures only in `--broadcast` mode. `--dry-run` (default)
  prints plan only; `--selftest` verifies Borsh/ed25519 locally.
- `broadcast/run.sh` — default dry-run preflight.
- `broadcast/submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_EX286`, `NEAR_ACCOUNT_ID`,
  `PRIVATE_KEY` are in env; runs preflight then `--broadcast`.
- `broadcast/README.md` — addresses, commands, env names, abort conditions, private-mempool
  note, rollback/exit plan.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-286-neko-legacy-nft-stake/broadcast
  ./run.sh                              # dry-run, no key, no broadcast
  node near_exploit.js --selftest       # local signing self-test
  # guarded broadcast only after reading the NO-GO:
  CONFIRM_BROADCAST=YES_EX286 NEAR_ACCOUNT_ID=... PRIVATE_KEY=... ./submit.sh
  ```
- **Preflight checks:** code hashes of stake/ft/GFF equal expected; `get_nft_id` returns GFF;
  requested tokens are owned by the respective legacy contract; prints fresh block height,
  supplies, token/record owners. Any mismatch aborts exit 2.
- **Expected output:** dry-run JSON (`evidence/dry_run_preflight.json`) with block ~231,310,486,
  supplies 844/195, token 1203/220 owners, 7 actions, 0.14 NEAR at 200 TGas/call; broadcast
  gate without confirmation refused exit 2 (`evidence/broadcast_gate_without_confirm.log`).
- **Simulation/fork evidence:** `evidence/poc_rerun_result_2026-12-30.json` (20/20 PASS),
  `evidence/poc_rerun.log`, `evidence/live_state_fresh.json`, `evidence/codehash_verification.json`.
- **Private-mempool submission:** none exists on NEAR; use own/private RPC and fast sequential
  submits; see §3.
- **Rollback/exit plan:** if a step fails, re-read preflight and stop; some records may be
  overwritten while NFTs remain in custody (no owner rescue). Never send funds/tokens to the
  contract; no second-stage bridge is needed when NO-GO. If a buyer appears later, sell on
  Tradeport/Apollo42/FewAndFar then off-ramp via CEX/Intents.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The exploit itself is live, unprivileged and proven with exact deployed
WASM (20/20 assertions at fresh pin; 1,039 GFF in custody). But the stolen asset has **no
observable exit**: live marketplace scans show **asks only** (Tradeport 19 from 5 N,
Apollo42 10 from 10.8 N with 0 GFF offers, FewAndFar 17 stale with empty bids), **zero
marketplace sales** in the latest 100 GFF transfers (2026-10-03 to 2026-12-27), and no DEX
pair. Under the campaign's exit rule, realizable value is **$0**; nominal ask-floor inventory
(~$11,662) is not cash. Expected net now = **$0**, max realizable = **$0**, min capital gas ≈
**$90.95** (under $500) — capital is not the blocker, exit liquidity is. **What would flip
this to GO:** a verified standing bid/offer or completed sale for GFF at a price that clears
gas/fees (even ≥0.03 NEAR gross per token, i.e. ≥$0.07 at live NEAR $2.2449), or a credible
OTC buyer/collection bid with proof of funds; then the same package can execute and realize
that bid. **Residual caveats for parent:** (1) Tradeport offer enumeration was blocked by
contract state size (>9 MB, `TOO_LARGE_CONTRACT_STATE`), so an unenumerated offer cannot be
excluded with absolute certainty; Apollo42 offers are 0 and no public bid surfaced, hence
MEDIUM confidence; (2) NEKO reward reserve ~$78 nominal is not counted (no verified exit,
rate-limited claim); (3) dossier's 31.2 N historical floor and 0.1 N/1 N scenarios are not
current market marks; (4) no broadcast/sign/transfer was performed.

## 11. Evidence index

- `evidence/live_state_fresh.json` — fresh block 231,295,805 raw `view_account`/`call_function`
  reads (code hashes, supplies, NEKO balances, token owners 1203/1204/220, record owners).
- `evidence/codehash_verification.json` — local WASM sizes, SHA-256, base58 hash match.
- `evidence/poc_rerun_result_2026-12-30.json`, `evidence/poc_rerun.log` — local near-sandbox
  rerun (20/20 assertions PASS, no mainnet tx).
- `evidence/dry_run_preflight.json`, `evidence/dry_run_preflight.err` — broadcast script
  dry-run at block 231,310,486; `evidence/broadcast_gate_without_confirm.log` — refusal exit 2.
- `evidence/gff_holders_live.json`, `evidence/gff_live_approvals_decoded.json` — holder/approval
  state (49 approved tokens; none in stake/ft custody).
- `evidence/tradeport_apollo_gff_listings_live.json`, `evidence/fewandfar_gff_listings_live.json`
  — live asks, empty bids, zero GFF offers in Apollo state prefix 6.
- `evidence/gff_recent_100_transfers.json`, `evidence/gff_recent_non_staking_transfers.json`
  — transfer history and non-staking tx details (no marketplace sales).
- `evidence/prices_live.json`, `evidence/calculations.json` — live prices, gas/min-capital and
  exit arithmetic.
- `evidence/siblings_overlap.json`, `evidence/external_reads_notes.md` — sibling/duplicate
  checks, UNVERIFIED notes, negative controls.
- Raw source artifacts read (read-only): dossier, `addresses/neko.json`,
  `waves/wave_38/work/neko/poc/poc_nft_auth_bypass.js`, `snapshot/*`, `evidence/*` (all cited
  evidence), and the local work WASM files.
- `UNVERIFIED` blockers/gaps: Tradeport offers could not be enumerated because contract state
  >9 MB returned `TOO_LARGE_CONTRACT_STATE` (Apollo offers = 0; public transfer history shows
  no sales; no standing bid found); NEKO DEX exit not verified; exact CEX/bridge withdrawal
  fees/minimums not quoted; off-chain/OTC buyer demand inherently unverifiable.
