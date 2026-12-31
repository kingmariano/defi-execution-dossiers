# EX-98 — Jackson Protocol — Sui (mainnet)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:07:45Z / checkpoint 359567179 (simulation checkpoint 359566870 at 21:06:29Z)
**Dossier:** `extractables/conditional/EX-98-jackson-protocol-bond-distributor-underpayment.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy `0xb54d…` JacksonBond distributor bug is **live** on Sui: fresh GraphQL simulation at
checkpoint 359566870 succeeds for `0xb54d…::distributor::create_bond<SUI>` with a zero-value
`coin::zero<SUI>()`, minting a `JacksonBond` NFT with `BondCreated{amount:"0"}` and attacker gas delta
`-8,209,628 MIST = 0.008209628 SUI` (~$0.0047). The USDC distributor `0xea3c…` mints the same way with
zero `Coin<USDC>`. **However there is no realizable exit:** all 9 live distributors have
`is_redeem_open = false`; `redeem_bond` (disassembled `b54d_distributor.dis` instructions 323–400) only
checks `is_redeem_open`, emits `BondRedeem`, and destroys the NFT — it transfers no `Coin` and makes no
payout; the `0x9000…` successor is sold out. No DEX pool, order book, or observable bid exists for these
legacy certificates, so realizable value is **$0**. Dossier face value (~$121k at July-2026 oracle; ~$115,929.73
at current market) is not cash. **Expected net now = $0.00; NO-GO (`no_go`).**

## 1. Dossier re-derivation against live state

Raw evidence: `evidence/live_state_graphql.json`, `evidence/live_simulations.json`,
`evidence/redeem_bond_disassembly_excerpt.txt`, `evidence/calculations.json`.

- **Live chain:** Sui mainnet. Fresh checkpoint 359567179 (`2026-12-24T21:07:45.527Z`, digest
  `KaoEXZoqnamuXZjxw3g7UFKxB6aXHguZJBcWY2XinVV`). Fresh simulation checkpoint 359566870
  (`2026-12-24T21:06:29.500Z`).
- **Package code unchanged:** `packageVersions(0xb54d…)` latest version 1 digest
  `C7n7EMkFNhNo4h32uzjdFAAW2cWRWEhtREYUvwqFVSet`, identical to the dossier recon publish digest; module
  disassembly still has `amount <= coin_value` (`Le` at instruction 52) in `create_bond` and
  `create_lp`, and `redeem_bond` contains no `coin::split`/`balance::split`/`transfer` of a payout token.
- **Live distributor objects (all `is_active=true`, all `is_redeem_open=false`):**

| Package | Distributor | Coin | `coin_value` | max | counter | remaining | redeem |
|---|---|---:|---:|---:|---:|---:|---|
| b54d | `0x6c0442…f43` | SUI | `280,000,000,000` MIST (280 SUI) | 100 | **0** | **100** | false |
| b54d | `0xea3cbf…293` | USDC | `1,000,000,000` raw (1,000 USDC) | 100 | **0** | **100** | false |
| b54d | `0xc136cc…dde` | USDC | `100,000` raw (0.1 USDC) | 100 | 2 | 98 | false |
| b54d | `0xdec060…fba` | SUI | `280,000` MIST | 100 | 3 | 97 | false |
| f548 | `0x5798ec…419` | USDC | `100,000` raw | 100 | 2 | 98 | false |
| f548 | `0xce91b6…a0d` | SUI | `28,000,000` MIST | 100 | 1 | 99 | false |
| 459b | `0x91f215…620` | SUI | `28,000,000` MIST | 100 | 1 | 99 | false |
| 9000 (final LP v2) | `0x9be134…2b0` | SUI | `300,000,000,000` MIST | 100 | 100 | 0 | false |
| 9000 (final LP v2) | `0x9d7277…cac` | USDC | `1,000,000,000` raw | 50 | 50 | 0 | false |

- **SystemState objects:** all 4 (`0x809384…a1d8`, `0xd3435d…14fc`, `0x172af5…dd80`, `0x5d99b2…5af0`)
  read `version = 1` live. Attacker only needs shared `SystemState` + shared `Distributor` + a
  `Coin<SUI>`/`Coin<USDC>`; no cap/allowlist/signature.
- **Simulation results (fresh checkpoint 359566870):**
  - `b54d_SUI_6c04_zero_payment` -> **success**, event `BondCreated{nft_id=0x65efe…, minter=0x…b54d1,
    coin_type=…::sui::SUI, amount:"0"}`, attacker SUI delta `-8,209,628` MIST.
  - `b54d_USDC_ea3c_zero_payment` -> **success**, event `BondCreated{coin_type=…::usdc::USDC, amount:"0"}`,
    attacker SUI delta `-8,559,229` MIST.
  - `b54d_SUI_6c04_one_mist_payment` -> **success**, `amount:"1"` (1 MIST sent to recipient).
  - `b54d_SUI_6c04_280SUI_plus1_abort2` -> **failed MoveAbort code 2** at `create_bond` instruction 60
    (`coin_value + 1` rejected, confirming the inverted `<=` cap).
  - `final_0x9000_SUI_9be_sold_out` and `final_0x9000_USDC_9d72_sold_out` -> **failed MoveAbort code 5**
    (`SoldOut`).
- **Bug vs dossier difference table**

| Dossier claim | Live observation (fresh pin/checkpoint) | Difference |
|---|---|---|
| Checkpoint 359101818; b54d counters 0, active true, redeem false; 0x9000 counters maxed | checkpoint 359567179; b54d counters still 0/active/redeem false; 0x9000 still 100/100 & 50/50 | State identical; only checkpoint advanced |
| Approx net_usd `121,000` = face value at July-2026 oracle prices SUI $0.729437 / USDC $0.9999 | Current market prices SUI $0.569851 / USDC $0.999739 give face value `$115,929.73`; **on-chain realizable value = $0** | Dossier face value uses stale oracle and is not proceeds; corrected to $0 realizable |
| `is_redeem_open=false`; `redeem_bond` only emits event/destroys, no token payout | Confirmed live on all 9 distributors and disassembly | No difference; decisive |
| `0x9000` sold out (abort code 5) | Confirmed live at both final distributors | No difference |
| Same deployer 5 packages; Sui only | DefiLlama `/protocol/jackson-protocol` chains=`Sui` (TVL $779.28); deployer scan/recon 5 packages all Sui | No other-chain siblings |

## 2. Cross-chain funding and repatriation (ETH treasury)

Evidence: `evidence/binance_sui_fees.json` (live Binance `getNetworkCoinAll`), `evidence/calculations.json`.

- **ETH/Ethereum -> Sui:** Binance route: deposit ETH/USDC on Ethereum, sell for SUI (spot ~0.1%),
  withdraw SUI on **Sui** network — live API: `withdrawFee = 0.06 SUI` (~$0.0342 at SUI $0.569851),
  `withdrawMin = 1 SUI` (~$0.5699), `minConfirm = 1`, `depositEnable=true`, `withdrawEnable=true`, `busy=false`,
  `estimatedArrivalTime = 1`. Alternative USDC on Sui: `withdrawFee = 0.1 USDC`, `withdrawMin = 3 USDC`,
  `minConfirm=1`, contract `0xdba346…::usdc::USDC` (live Binance network entry). Fallback: Wormhole Portal /
  Circle CCTP USDC to Sui -> swap to SUI on a Sui DEX; exact bridge fee/time **UNVERIFIED**; gas token SUI
  can also be obtained by swapping wETH/wUSDC on Sui. Minimum all-in funding from an empty Ethereum wallet:
  ~`$0.64` (1 SUI min + 0.06 SUI fee = $0.604 + ~$0.006 Ethereum gas + ~$0.03 trade/route buffer).
- **Sui -> ETH:** For any residual SUI, Binance deposit SUI (1 conf), sell SUI/USDT/ETH (0.1%), withdraw ETH
  on Ethereum network: live API `withdrawFee = 0.00015 ETH` (~$0.230), `withdrawMin = 0.001 ETH` (~$1.531),
  `minConfirm=6`; deposit/withdraw enabled. Fallback: Wormhole/CCTP to Ethereum USDC (fee/time UNVERIFIED).
  **No profit to repatriate:** certificates have $0 realizable value; only residual SUI gas (~$0.005) remains.
- **Net repatriated value:** **$0.00** realizable; if funding 1 SUI for gas, net is -$0.64 including fees, or
  -$0.0047 if already holding SUI on Sui. Gas token acquisition (SUI) is as above; no USD profit route exists.

## 3. Private mempool / front-running

Sui is non-EVM and has **no private mempool/Flashbots-style relay**: transactions are submitted to validators
via fullnode/GraphQL/gRPC and ordered by Sui consensus. Mitigation: build the entire mint as a single atomic
PTB (`tx.mjs` does `coin::zero` + `create_bond` in one PTB), submit to a trusted fullnode/own node, keep low
profile. Copycat analysis: any address can call the same shared distributor; another sender can consume one
of the 100 counter slots (or copy our PTB) but captures **$0** because there is no observable exit / payout.
Our tx either succeeds (counter+1) or aborts if the cap is reached; no profit can be stolen. There is no
ordering/front-running exposure that changes monetary value.

## 4. Flashloan feasibility

Evidence: `evidence/calculations.json`, `evidence/live_simulations.json`.

1. **Atomic flashloan of required asset (`Coin<SUI>` / `Coin<USDC>`):** required payment is **0 raw**
   (`coin::zero<SUI>()` / `coin::zero<USDC>()`); if a nonzero cert is desired, 1 MIST = `1e-9 SUI` =
   **$5.70e-10** (or 1 micro-USDC = $1e-6). Borrowing is unnecessary: borrowing 1 MIST would add a fee/repayment
   liability greater than the 0.000000001 SUI principal and require a lender attestation; borrowing 0 has no
   economic or protocol effect. Verified gas: `0.008209628 SUI` = **$0.004678** per SUI zero-payment call
   (USDC call `$0.004877`); total capital is dust under the $500 budget.
2. **Acquisition-only flashloan:** no token acquisition is required — `0x2::coin::zero` creates the zero-value
   coin from no funds; 1 MIST comes from `splitCoins(tx.gas,[1])` (gas coin dust, not a flashloan). No
   acquisition-only loan is needed or useful.
3. **LP/receipt/PT token flashloan:** not applicable — the entry point takes a plain `Coin<Ty0>` and there is
   no LP/receipt/PT token involved; minted `JacksonBond` is an NFT, not a flash-mintable token.
4. **Flashloan + collateralized loop:** not applicable — no collateralization/position/loop exists; certificates
   cost 0 and cap at 100 per distributor; looping requires only gas, and every certificate has $0 exit.
5. **Cross-chain / non-atomic variant:** not needed — the exploit is one atomic Sui PTB; funding for gas is
   only cross-chain funding (~$0.64 via Binance). If one wanted a batch of 100 mints, sequential PTBs or one
   batched PTB need no flashloan (gas-only ~$0.47 upper bound for 100 SUI calls); cross-chain flash liquidity
   is not applicable on Sui.
6. **Final determination:** **unnecessary (capital is dust) — no flashloan feasible/needed**, fee `$0`,
   repayment `$0`, liquidity requirement `0`; `verdict.json`: `flashloan_feasible=false`,
   `flashloan_provider="none — required payment 0 MIST; gas 0.00821 SUI ($0.0047) dust; no borrow/fee/repayment"`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** `$0.64` via Binance withdrawal minimum 1 SUI + 0.06 SUI fee + Ethereum funding
  gas/trade buffer (1.06 SUI × $0.569851 = $0.604 + $0.036 = $0.640); **fits the $500 budget**. If SUI is
  already held on Sui, minimum on-chain capital is **$0.00468** (`0.008209628 SUI`). No shortfall.
- **Loopability:** `loopable=false`, `loops=0` for monetary value: the b54d distributors allow up to 100 calls
  each (`counter` 0→100) and can be called permissionlessly in separate PTBs; 100 SUI calls gas upper bound
  `0.821 SUI = $0.468`, but every NFT has $0 realizable exit so cumulative profit is **$0** and loop count has
  no economic purpose. Binding constraint: no exit/redemption; stop condition: cap 100 or no buyer. Not a
  going-concern loop.

## 6. Maximum profit and siblings

| Target / package | Chain / address | Coin / face value | Live state (counter/max) | Face value (market) | Realizable extractable | Status / evidence |
|---|---|---|---:|---:|---:|---|
| b54d `create_bond` SUI | Sui — dist `0x6c0442…f43` | SUI 280 | 0/100, active, redeem false | 100 × 280 SUI × $0.569851 = **$15,955.83** | **$0.00** | live zero-mint proof; no exit |
| b54d `create_bond` USDC | Sui — dist `0xea3cbf…293` | USDC 1,000 | 0/100, active, redeem false | 100 × 1,000 × $0.999739 = **$99,973.90** | **$0.00** | live zero-mint proof; no exit |
| b54d small SUI/USDC | `0xdec0…` / `0xc136…` | 0.00028 SUI / 0.1 USDC | 97/100 and 98/100 | ~$0.03 / ~$9.80 | **$0.00** | same code; no exit |
| f548 SUI/USDC | `0xce91…` / `0x5798…` | 0.028 SUI / 0.1 USDC | 99/100 and 98/100 | ~$2.77 / ~$9.80 | **$0.00** | same code; no exit |
| 459b SUI | `0x91f2…` | 0.028 SUI | 99/100 | ~$2.77 | **$0.00** | same code; no exit |
| 9000 final LP v2 | `0x9be1…` / `0x9d72…` | 300 SUI / 1,000 USDC | 100/100 and 50/50 sold out | $0 mintable | **$0.00** | abort code 5 verified |

- **Total face value** of immediately mintable b54d inventory at current market: **$115,929.73**; **max
  realizable extractable value = $0.00** because there is no on-chain payout or observable exit. What caps
  total: zero realizable exit; 100 cap/config and gas only. Arithmetic:
  `100*280*0.569851 + 100*1000*0.999739 = 15,955.828 + 99,973.900 = $115,929.728` paper, `$0` cash.
- **Siblings:** all 4 legacy package IDs from the same deployer (`b54d`, `f548`, `459b`, `9000`) are on Sui
  only; DefiLlama `/protocol/jackson-protocol` chains=`Sui` (TVL $779.28); no other chain/factory in dossier
  lineage scan. `pocs/INDEX.csv` has only EX-98; grep found no duplicate report/dossier targeting Jackson
  (EX-114 mention is Astro, unrelated). No other Sui package with same inverted check beyond these five.

## 7. Timing, locks and maturity

- **Gate:** none — any unprivileged Sui address can submit the PTB immediately (`counter` live 0 < max 100,
  `is_active=true`, SystemState version 1, package digest unchanged). No lock/maturity (`maturity_days=0`,
  `maturity_date=""`) and no permissionless manufacture needed; the blocker is **no realization path**, not
  a time gate.
- **Execution calendar:** T0 (now) fund SUI via Binance (~1–10 min) or already hold gas -> T1 build/simulate
  PTB (seconds) -> T2 minted JacksonBond NFT in caller wallet (gas `0.00821 SUI`) -> T3 no buyer/redemption
  (`is_redeem_open=false`; off-chain settlement unverified/optional, `redeem_bond` would only emit event and
  burn NFT) -> exit value `$0`. If issuer later enables a real payout (not present in code), mature/exit
  date would be issuer-defined and must be re-evaluated.
- **What would flip verdict:** issuer/Host adds an on-chain redeem path that transfers actual `Coin`/SUI/USDC
  (or an observable secondary market bid) at a price exceeding gas/bridge costs; or `is_redeem_open` becomes
  true with a payout contract/pool. Simply setting `is_redeem_open=true` on current code would still only
  emit an event and destroy the NFT (no payout), so not enough.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| No realizable exit: legacy certificates have no on-chain payout; off-chain honor not guaranteed | H | H | Do not mint expecting profit; label face value paper only; exit quote/order book check = none | Decisive NO-GO blocker |
| `is_redeem_open=false` / redeem only emits event + destroys NFT | H | H | Verified disassembly and all 9 live states; do not burn NFTs based on assumptions | Off-chain issuer could still disavow or reject zero-amount certs |
| Smart contract/package state: counter reached 100, `is_active` false, new package version | L | L | Preflight checks package digest `C7n7…`, active, counter<max, coin type; simulation abort conditions | Admin can update distributor / raise cap or deactivate via HandlerCap |
| Execution gas/PTB/RPC failure | L | L | Single atomic PTB; preflight simulate; gas budget; only 0.00821 SUI spent per failed call | RPC outage; minimal gas loss |
| MEV/front-running / copycat on Sui (no private mempool) | L | L | Single atomic PTB; no value to steal ($0 exit); own node/fullnode if desired | Another address can consume counter slots; no monetary loss |
| Market/valuation: face value depends on stale oracle/price; no bids | H | H | Use $0 realizable, not $121k/$115.9k face; do not count oracle/NAV marks as cash | Price/oracle irrelevant to $0 exit |
| Bridge/CEX funding: Binance maintenance/region/freeze, min 1 SUI, fee 0.06 SUI | L | L | Check live `depositEnable/withdrawEnable/busy`; fallback Wormhole/CCTP or hold SUI; test small | Up to ~$0.64 funding could be delayed/stuck |
| Regulatory/legal/securities: NFTs/certificates may be securities/contracts; KYC/sanctions | M | M | No public marketing; small gas only; legal advice recommended; avoid restricted jurisdictions | Issuer/regulator could restrict; no profit anyway |
| Counterparty/admin: deployer `UpgradeCap`/HandlerCap can change distributor/recipient/redeem state | M | M | Preflight reads live objects; abort on changes; never rely on off-chain promise | Admin can disable or alter terms; off-chain obligations unenforceable on-chain |
| Worst-case loss: funding 1 SUI min + 0.06 fee + ETH gas + up to 100 call gas | M | L | Cap calls; fund only minimal 1 SUI; no flashloan/leverage | ~$0.64 if funding lost/stuck; max ~$1.11 with 100 calls gas; downside bounded |

Worst-case loss: if funding via Binance, ~**$0.64** can be tied up/stuck (1 SUI min + 0.06 SUI fee + Ethereum
gas/trade buffer); on-chain gas for one call is **$0.00468**; 100 calls gas upper bound **$0.468**; there is no
upside other than a currently nonexistent secondary/redemption market.

## 9. Execution package

`broadcast/` is self-contained (`package.json`, `tx.mjs`, `run.sh`, `messages.json`, `README.md`):

- `tx.mjs` — reads live distributor via GraphQL, aborts if inactive/sold out/coin type mismatch, builds
  signed/unsigned PTB `coin::zero<SUI>()` + `b54d::distributor::create_bond<SUI>(SystemState, Distributor,
  zero)`; default `simulateTransaction`; `--broadcast` requires `CONFIRM_BROADCAST=YES` and
  `SUI_PRIVATE_KEY` (bech32) read from env and never logged; prints digest/effects only.
- `run.sh` — default `--dry-run`: no key/signing, prints preflight + `BondCreated amount:"0"` and gas delta.
  `--broadcast` explicitly gated by `CONFIRM_BROADCAST=YES`; `SUI_ADDRESS` needed for dry-run.
  Tested dry-run success is saved in `evidence/broadcast_dryrun_success.log` (checkpoint 359570695, version
  590983162, counter 0, `BondCreated amount "0"`, balance delta `-8,209,628 MIST`).
- `messages.json` — structured unsigned PTB + live preflight object + all live simulation cases
  (success zero SUI/USDC, 1 MIST success, 280 SUI+1 abort code 2, 0x9000 abort code 5).
- **Private-mempool route:** none on Sui (non-EVM); direct validator/fullnode GraphQL; single atomic PTB.
- **Rollback/exit plan:** PTB is atomic; failed simulation/broadcast leaves no NFT and costs only gas; no
  custody contract/funds locked; abandon or burn-mint is not needed; no address key is stored in files.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The zero-payment mint is real and permissionless on live b54d (`counter=0/100`,
`active=true`, package digest unchanged), but **the realizable value is $0**: all 9 distributors have
`is_redeem_open=false`; `redeem_bond` only emits an event and destroys the NFT with no token transfer; the
final 0x9000 package is sold out; there is no DEX pool, order book, or observable bid for legacy
`JacksonBond` NFTs. Dossier face value (~$121k stale-oracle; $115,929.73 current-market) is not cash. Under
campaign economics (`expected_profit_now_usd >= $5` required for GO; no exit = $0 realizable), the verdict is
**NO-GO**. Expected now = `$0.00`; max realizable = `$0.00`; minimum capital = `$0.64` via CEX funding (or
`$0.00468` if already holding SUI gas); flashloan unnecessary/dust. What would change the verdict: an
observable on-chain/off-chain buyer or issuer redemption paying real SUI/USDC above gas/costs (and then the
existing 0xb54d/`f548`/`459b` unsold inventory could be re-evaluated). Residual caveats: off-chain
redemption policy and secondary-market bids are **UNVERIFIED** (no observable venue found); on-chain payout
absence is verified; Binance fee/limit data is live but exchange availability/KYC depends on user region.

## 11. Evidence index

- `evidence/live_state_graphql.json` — raw GraphQL checkpoint + all 9 distributor objects + 4 SystemState
  objects + 5 JacksonBond objects + package version digest `C7n7…`.
- `evidence/live_simulations.json` — fresh Sui GraphQL simulations at checkpoint 359566870 (b54d SUI/USDC
  zero payment, 1 MIST, 280+1 abort, 0x9000 sold-out aborts) and raw events/balance changes.
- `evidence/redeem_bond_disassembly_excerpt.txt` — `b54d_distributor.dis` excerpt showing `redeem_bond`
  checks/emits/destroys with no payout.
- `evidence/calculations.json` — live state, face vs realizable, gas arithmetic, Binance fees, min capital,
  flashloan math, dossier reconciliation.
- `evidence/binance_sui_fees.json` — raw Binance public network fee/limits for SUI/USDC/ETH networks.
- `evidence/sim_ex98.mjs`, `evidence/broadcast_dryrun_success.log` — reproduction script and dry-run log.
- `broadcast/` files listed in `verdict.json.files`. **UNVERIFIED:** Wormhole/CCTP fallback fee/time, exact
  off-chain redemption policy/bids, Binance regional availability; all on-chain exit/payout absence verified.
